extends SceneTree


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var data: Dictionary = GameData.load_state()
	if data.is_empty():
		printerr("[S2-TEST] ERROR: GameData.load_state devolvió un Dictionary vacío")
		quit(1)
		return

	print("[S2-TEST] JSON válido")
	print("[S2-TEST] Estado inicial: ", data.get("current_state"))
	print("[S2-TEST] Destinos en JSON: ", data.get("destinations", []).size())
	print("[S2-TEST] Eventos en JSON: ", data.get("events", []).size())

	var packed_scene := load("res://Main.tscn") as PackedScene
	if packed_scene == null:
		printerr("[S2-TEST] ERROR: no se pudo cargar Main.tscn")
		quit(1)
		return

	var main_scene := packed_scene.instantiate()
	root.add_child(main_scene)
	await process_frame

	var controller = main_scene.get_node_or_null("FSMController")
	if controller == null:
		printerr("[S2-TEST] ERROR: falta FSMController en Main.tscn")
		quit(1)
		return

	if controller.destination_catalog.size() != 2:
		printerr("[S2-TEST] ERROR: FSM no cargó los 2 destinos")
		quit(1)
		return
	if controller.event_catalog.size() != 3:
		printerr("[S2-TEST] ERROR: FSM no cargó los 3 eventos")
		quit(1)
		return
	if controller.destination_option == null:
		printerr("[S2-TEST] ERROR: no se encontró DestinationOption en el diálogo")
		quit(1)
		return
	if controller.destination_option.item_count != 1:
		printerr("[S2-TEST] ERROR: el selector debe excluir el puerto de origen y contener 1 destino")
		quit(1)
		return

	print("[S2-TEST] FSM cargó el catálogo de destinos y eventos")
	print("[S2-TEST] Selector de destinos: ", controller.destination_option.item_count, " opciones")

	# The origin (port_a) is excluded, so port_b is the only selectable option.
	controller.destination_option.select(0)
	var selected_destination: Dictionary = controller._selected_destination()
	if str(selected_destination.get("id", "")) != "port_b":
		printerr("[S2-TEST] ERROR: la única opción disponible no devuelve port_b")
		quit(1)
		return

	controller.request_state(controller.State.PORT_IDLE, {"test": true})
	controller._on_destination_confirmed()
	if controller.current_state != controller.State.PORT_TRAVEL:
		printerr("[S2-TEST] ERROR: confirmar destino no inició el viaje")
		quit(1)
		return
	if int(controller.dobloons_onboard) != 50:
		printerr("[S2-TEST] ERROR: el saldo cambió al confirmar la salida; el consumo debe ocurrir durante el viaje")
		quit(1)
		return
	if not is_equal_approx(controller.simulated_travel_seconds, 100.0):
		printerr("[S2-TEST] ERROR: la duración de port_b no coincide con 500 unidades / 5 unidades por segundo (100 s)")
		quit(1)
		return
	if str(controller.current_destination.get("id", "")) != "port_b":
		printerr("[S2-TEST] ERROR: el destino activo no es port_b")
		quit(1)
		return

	print("[S2-TEST] Destino seleccionado: ", controller.current_destination.get("name"))
	print("[S2-TEST] Duración aplicada: ", int(controller.simulated_travel_seconds), " s")
	print("[S2-TEST] Saldo inicial conservado al zarpar: ", controller.dobloons_onboard)

	# Force a catalog event deterministically at the midpoint. The travel tick
	# consumption should happen before the event freezes the simulation.
	var forced_event: Dictionary = controller.event_catalog[0].duplicate(true)
	forced_event["trigger_chance"] = 1.0
	controller.event_catalog = [forced_event]
	controller.travel_elapsed = 49.9
	controller._process(0.2)
	# A catalog event marked auto_resolve transitions through EVENT and back
	# to PORT_TRAVEL within the same _process() call. Verify that it triggered
	# and resolved, rather than requiring EVENT to remain the final state.
	if not controller.event_triggered_this_trip:
		printerr("[S2-TEST] ERROR: el evento forzado no se activó")
		quit(1)
		return
	if str(controller._event_data.get("id", "")) != str(forced_event.get("id", "")):
		printerr("[S2-TEST] ERROR: el evento activo no coincide con el catálogo")
		quit(1)
		return
	if controller.current_state != controller.State.PORT_TRAVEL and controller.current_state != controller.State.EVENT:
		printerr("[S2-TEST] ERROR: el evento no dejó el viaje en EVENT ni lo reanudó en PORT_TRAVEL")
		quit(1)
		return
	if int(controller.last_consumed_tick) != 10 or int(controller.dobloons_onboard) != 40:
		printerr("[S2-TEST] ERROR: el combustible no se consumió por intervalos durante los primeros 50 s; se esperaban 10 intervalos y saldo 40")
		quit(1)
		return
	print("[S2-TEST] Evento de catálogo activado: ", controller._event_data.get("id"))
	print("[S2-TEST] Consumo durante el viaje: 10 doblones en 10 intervalos; saldo ", controller.dobloons_onboard)

	# The catalog event may auto-resolve during _process(), so it can already
	# have returned to PORT_TRAVEL before this acknowledgment call.
	if controller.current_state == controller.State.EVENT:
		controller._on_event_acknowledged()
	if controller.current_state != controller.State.PORT_TRAVEL:
		printerr("[S2-TEST] ERROR: resolver evento no reanudó el viaje")
		quit(1)
		return
	print("[S2-TEST] Confirmar evento reanuda el viaje")

	# Check pause and resume transitions.
	if not controller.request_state(controller.State.PAUSED_AT_SEA):
		printerr("[S2-TEST] ERROR: no se pudo pausar el viaje")
		quit(1)
		return
	if controller.current_state != controller.State.PAUSED_AT_SEA:
		printerr("[S2-TEST] ERROR: el estado de pausa no se aplicó")
		quit(1)
		return
	if not controller.request_state(controller.State.PORT_TRAVEL):
		printerr("[S2-TEST] ERROR: no se pudo reanudar el viaje")
		quit(1)
		return
	print("[S2-TEST] Pausa y reanudación correctas")

	# Complete the remaining trip without another random event.
	controller.event_triggered_this_trip = true
	controller.travel_elapsed = controller.simulated_travel_seconds - 0.1
	controller._process(0.2)
	if controller.current_state != controller.State.PORT_IDLE:
		printerr("[S2-TEST] ERROR: completar el tiempo de viaje no devolvió el estado a PORT_IDLE")
		quit(1)
		return
	if not controller.current_destination.is_empty():
		printerr("[S2-TEST] ERROR: el destino activo no se limpió al llegar")
		quit(1)
		return
	if controller.travel_elapsed != 0.0:
		printerr("[S2-TEST] ERROR: el tiempo de viaje no se reinició al llegar")
		quit(1)
		return

	print("[S2-TEST] Llegada a Puerto B: correcta")
	print("[S2-TEST] Destino y temporizador limpiados")
	print("[S2-TEST] INTEGRACIÓN, EVENTOS, PAUSA Y VIAJE COMPLETADOS")
	quit(0)

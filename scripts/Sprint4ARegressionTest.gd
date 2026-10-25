extends SceneTree

func _initialize() -> void:
	call_deferred("_run_test")


func _fail(message: String) -> void:
	printerr("[S4A-TEST] ERROR: ", message)
	quit(1)


func _run_test() -> void:
	var data: Dictionary = GameData.load_state()
	if data.is_empty():
		_fail("GameData.load_state no devolvió datos válidos")
		return

	# Old S2 schema must remain valid without any Macro navigation fields.
	var old_schema: Dictionary = data.duplicate(true)
	old_schema.erase("origin_id")
	old_schema.erase("boat_types")
	old_schema["ship"].erase("speed")
	old_schema["ship"].erase("boat_type")
	for destination in old_schema["destinations"]:
		destination.erase("x")
		destination.erase("y")
	if not GameData._validate(old_schema):
		_fail("el esquema antiguo de S2 dejó de ser válido")
		return
	print("[S4A-TEST] Compatibilidad con esquema S2 sin campos nuevos: OK")

	var packed_scene := load("res://Main.tscn") as PackedScene
	if packed_scene == null:
		_fail("no se pudo cargar Main.tscn")
		return
	var main_scene := packed_scene.instantiate()
	root.add_child(main_scene)
	await process_frame
	var controller = main_scene.get_node_or_null("FSMController")
	if controller == null:
		_fail("falta FSMController")
		return

	# Coordinate-based duration and invalid-speed fallback.
	var port_b: Dictionary = controller._find_destination_by_id("port_b")
	var expected_distance := Vector2(300.0, 200.0).distance_to(Vector2(600.0, 600.0))
	var expected_duration: float = expected_distance / float(controller._active_boat_speed())
	if not is_equal_approx(controller._calculate_travel_duration(port_b), expected_duration):
		_fail("la duración por coordenadas no coincide con distancia / velocidad del barco activo")
		return
	var expected_cost := int(ceil(expected_duration / 5.0))
	if controller._estimate_travel_cost(expected_duration) != expected_cost:
		_fail("el costo estimado no coincide con ceil(duración / 5)")
		return
	if controller._estimate_travel_cost(100.1) != 21:
		_fail("el costo no redondeó hacia arriba una duración con intervalo parcial")
		return
	var original_speed: Variant = controller._game_data["ship"]["speed"]
	var original_boat_speed: Variant = controller._game_data.get("boat_types", {}).get("rowboat", {}).get("speed", null)
	controller._game_data["ship"]["speed"] = 0.0
	if controller._game_data.has("boat_types") and controller._game_data["boat_types"].has("rowboat"):
		controller._game_data["boat_types"]["rowboat"]["speed"] = 0.0
	if not is_equal_approx(controller._calculate_travel_duration(port_b), float(port_b["travel_seconds"])):
		_fail("speed <= 0 no usó travel_seconds como respaldo")
		return
	controller._game_data["ship"]["speed"] = original_speed
	if original_boat_speed != null:
		controller._game_data["boat_types"]["rowboat"]["speed"] = original_boat_speed
	var original_x: Variant = port_b["x"]
	var original_y: Variant = port_b["y"]
	port_b.erase("x")
	port_b.erase("y")
	if not is_equal_approx(controller._calculate_travel_duration(port_b), float(port_b["travel_seconds"])):
		_fail("coordenadas ausentes no usaron travel_seconds como respaldo")
		return
	port_b["x"] = original_x
	port_b["y"] = original_y
	print("[S4A-TEST] Duración por coordenadas y respaldos por velocidad/coordenadas: OK")

	controller.request_state(controller.State.PORT_IDLE, {"test": true})
	var starting_balance: int = controller.dobloons_onboard
	var port_a: Dictionary = controller._find_destination_by_id("port_a")
	var estimated_cost_for_route: int = int(controller._estimate_travel_cost(expected_duration))
	controller.dobloons_onboard = estimated_cost_for_route - 1
	var insufficient_balance: int = controller.dobloons_onboard
	controller.destination_option.select(0)
	controller._on_destination_confirmed()
	if controller.current_state != controller.State.PORT_IDLE or controller.dobloons_onboard != insufficient_balance:
		_fail("la ruta con saldo insuficiente no fue rechazada sin cobrar")
		return
	controller.dobloons_onboard = starting_balance
	print("[S5-2-TEST] Estimación de costo y rechazo por saldo insuficiente: OK")
	var port_b_x: float = float(port_b["x"])
	var port_b_y: float = float(port_b["y"])
	# Mutate the catalog entry itself so the selected destination sees the test coordinates.
	for index in range(controller.destination_catalog.size()):
		if str(controller.destination_catalog[index].get("id", "")) == "port_b":
			controller.destination_catalog[index]["x"] = float(port_a["x"])
			controller.destination_catalog[index]["y"] = float(port_a["y"])
			break
	controller.destination_option.select(0)
	controller._on_destination_confirmed()
	if controller.current_state != controller.State.PORT_IDLE or controller.dobloons_onboard != starting_balance:
		_fail("la ruta de distancia cero no se rechazó antes de cobrar")
		return
	for index in range(controller.destination_catalog.size()):
		if str(controller.destination_catalog[index].get("id", "")) == "port_b":
			controller.destination_catalog[index]["x"] = port_b_x
			controller.destination_catalog[index]["y"] = port_b_y
			break
	print("[S4A-TEST] Distancia cero rechazada sin descontar coste: OK")

	# Start a valid trip to port_b using the sole destination option.
	controller.destination_option.select(0)
	controller._on_destination_confirmed()
	if controller.current_state != controller.State.PORT_TRAVEL:
		_fail("no se pudo iniciar el viaje a port_b")
		return
	if controller.dobloons_onboard != starting_balance:
		_fail("se descontaron doblones al confirmar la salida; solo deben consumirse durante el viaje")
		return
	if not is_equal_approx(controller.simulated_travel_seconds, expected_duration):
		_fail("el controlador no aplicó la duración calculada")
		return
	if controller.last_consumed_tick != 0:
		_fail("last_consumed_tick no empezó en cero")
		return
	controller.event_triggered_this_trip = true
	controller._process(1.0)
	var eta_after_one_second := int(ceil(controller.simulated_travel_seconds - controller.travel_elapsed))
	if eta_after_one_second >= int(ceil(controller.simulated_travel_seconds)):
		_fail("la ETA no disminuyó tras un segundo de navegación")
		return

	# Crossing the five-second boundary charges once; pausing does not progress.
	controller.travel_elapsed = 4.9
	controller.last_consumed_tick = 0
	controller._process(0.1)
	if controller.last_consumed_tick != 1:
		_fail("el primer intervalo de consumo no se registró")
		return
	var balance_after_first_tick: int = controller.dobloons_onboard
	controller.request_state(controller.State.PAUSED_AT_SEA)
	controller._process(20.0)
	if controller.travel_elapsed < 4.99 or controller.dobloons_onboard != balance_after_first_tick:
		_fail("el progreso o consumo avanzó durante la pausa")
		return
	controller.request_state(controller.State.PORT_TRAVEL)
	controller._process(0.1)
	if controller.dobloons_onboard != balance_after_first_tick:
		_fail("se cobró dos veces al reanudar")
		return
	print("[S4A-TEST] Pausa/reanudación entre ticks sin doble cobro: OK")

	# EVENT must freeze both travel progress and consumption.
	controller.request_state(controller.State.EVENT, {"test": true})
	var elapsed_at_event: float = controller.travel_elapsed
	var balance_at_event: int = controller.dobloons_onboard
	controller._process(10.0)
	if controller.travel_elapsed != elapsed_at_event or controller.dobloons_onboard != balance_at_event:
		_fail("el progreso o consumo avanzó durante EVENT")
		return
	controller.resolve_event(controller.State.PORT_TRAVEL, {"test": true})
	controller._process(5.0)
	if controller.last_consumed_tick < 2:
		_fail("el consumo no continuó después de resolver EVENT")
		return
	print("[S4A-TEST] EVENT congela progreso y consumo: OK")

	# Complete the trip and ensure the origin advances to the reached port.
	controller.event_triggered_this_trip = true
	controller.travel_elapsed = controller.simulated_travel_seconds - 0.1
	controller.last_consumed_tick = int(floor(controller.travel_elapsed / 5.0))
	controller._process(0.2)
	if controller.current_state != controller.State.PORT_IDLE:
		_fail("el viaje no terminó en PORT_IDLE")
		return
	if controller.origin_id != "port_b" or not controller.current_destination.is_empty():
		_fail("el origen no se actualizó o el destino activo no se limpió")
		return
	print("[S4A-TEST] Llegada actualiza origin_id y limpia destino: OK")

	# A new trip resets the consumption tick counter.
	controller.destination_option.select(0)
	controller._on_destination_confirmed()
	if controller.current_state != controller.State.PORT_TRAVEL or controller.last_consumed_tick != 0:
		_fail("el segundo viaje no reinició last_consumed_tick")
		return
	controller.event_triggered_this_trip = true
	controller.dobloons_onboard = 1
	controller.travel_elapsed = 4.9
	controller.last_consumed_tick = 0
	controller._process(0.1)
	if controller.current_state != controller.State.ADRIFT:
		_fail("el agotamiento de doblones no llevó a ADRIFT")
		return
	controller._refresh_ui()
	if controller.eta_label != null and controller.eta_label.text.contains("-"):
		_fail("la ETA se mostró negativa")
		return
	print("[S5-3-TEST] Agotamiento de doblones en una emergencia simulada lleva a ADRIFT sin saldo negativo: OK")

	# ADRIFT recovery grants emergency fuel and resumes the same route in place.
	# Extend the test route so it cannot complete while consumption is verified.
	controller.simulated_travel_seconds = maxf(controller.simulated_travel_seconds, 60.0)
	var emergency_destination_id: String = str(controller.current_destination.get("id", ""))
	var emergency_origin_id: String = controller.origin_id
	var elapsed_at_adrift: float = controller.travel_elapsed
	var consumed_tick_at_adrift: int = controller.last_consumed_tick
	var balance_at_adrift: int = controller.dobloons_onboard
	controller._process(15.0)
	if controller.travel_elapsed != elapsed_at_adrift or controller.last_consumed_tick != consumed_tick_at_adrift or controller.dobloons_onboard != balance_at_adrift:
		_fail("el tiempo a la deriva avanzó el viaje o alteró el consumo")
		return
	controller._on_cta_pressed()
	if controller.current_state != controller.State.PORT_TRAVEL:
		_fail("la recuperación de ADRIFT no reanudó el viaje")
		return
	if controller.dobloons_onboard != balance_at_adrift + controller.emergency_doubloons:
		_fail("la recuperación no añadió exactamente el combustible de emergencia")
		return
	if str(controller.current_destination.get("id", "")) != emergency_destination_id:
		_fail("la recuperación perdió el destino activo")
		return
	if controller.origin_id != emergency_origin_id:
		_fail("la recuperación cambió el puerto de origen")
		return
	if not is_equal_approx(controller.travel_elapsed, elapsed_at_adrift) or controller.last_consumed_tick != consumed_tick_at_adrift:
		_fail("la recuperación no conservó el progreso y el contador de consumo")
		return
	if controller.dobloons_onboard < 0:
		_fail("el saldo quedó negativo después de la recuperación")
		return
	# The already-consumed interval must not be charged again after resuming.
	controller.event_triggered_this_trip = true
	controller._process(0.1)
	if controller.last_consumed_tick != consumed_tick_at_adrift or controller.dobloons_onboard != balance_at_adrift + controller.emergency_doubloons:
		_fail("la recuperación generó un cobro duplicado o retroactivo")
		return
	# The next five-second boundary should charge exactly one new interval.
	controller.travel_elapsed = 9.9
	controller._process(0.1)
	if controller.last_consumed_tick != 2 or controller.dobloons_onboard != balance_at_adrift + controller.emergency_doubloons - 1:
		_fail("el siguiente intervalo tras la recuperación no se cobró exactamente una vez")
		return
	controller._process(0.1)
	if controller.last_consumed_tick != 2 or controller.dobloons_onboard != balance_at_adrift + controller.emergency_doubloons - 1:
		_fail("se volvió a cobrar un intervalo ya consumido tras la recuperación")
		return
	print("[S5-3-TEST] ADRIFT conserva progreso y evita cobros durante la deriva o duplicados: OK")
	print("[S5-3-TEST] TODAS LAS PRUEBAS DE REGRESIÓN COMPLETADAS")
	quit(0)

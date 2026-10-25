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
	if controller.destination_option.item_count != 2:
		printerr("[S2-TEST] ERROR: el selector no contiene 2 destinos")
		quit(1)
		return

	print("[S2-TEST] FSM cargó el catálogo de destinos y eventos")
	print("[S2-TEST] Selector de destinos: ", controller.destination_option.item_count, " opciones")
	print("[S2-TEST] Casco: ", controller.hull_hp, "/", controller.hull_max)
	print("[S2-TEST] Doblones iniciales: ", controller.dobloons_onboard)
	print("[S2-TEST] INTEGRACIÓN BÁSICA CORRECTA")

	quit(0)

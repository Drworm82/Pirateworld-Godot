extends SceneTree

var _failures := 0


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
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
	var summary: AcceptDialog = main_scene.get_node_or_null("UI/TripSummaryDialog")
	_expect(summary != null, "Main incluye el diálogo de resumen")
	if summary == null:
		quit(1)
		return

	controller.trip_start_doubloons = 20
	controller.trip_start_hull_hp = 100
	controller.dobloons_onboard = 16
	controller.hull_hp = 92
	controller._show_trip_summary(65.0, {"id": "port_b", "name": "Puerto B"}, -4, 8)
	_expect(summary.title == "Resumen del viaje", "el diálogo tiene título de resumen")
	_expect(summary.dialog_text.contains("Puerto B"), "el resumen identifica el destino")
	_expect(summary.dialog_text.contains("1 min 05 s"), "el resumen muestra la duración")
	_expect(summary.dialog_text.contains("-4"), "el resumen muestra doblones netos negativos")
	_expect(summary.dialog_text.contains("Daño al casco: 8"), "el resumen muestra daño acumulado al casco")

	controller._show_trip_summary(30.0, {"id": "port_c", "name": "Puerto C"}, 5, 0)
	_expect(summary.dialog_text.contains("+5"), "el resumen muestra doblones netos positivos")
	_expect(summary.dialog_text.contains("Daño al casco: 0"), "el resumen admite daño cero")

	print("RESULTADO: %s (%d fallos)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _expect(condition: bool, message: String) -> void:
	if condition:
		print("OK: ", message)
	else:
		_failures += 1
		push_error("FALLO: " + message)


func _fail(message: String) -> void:
	_failures += 1
	printerr("[S5-7-TEST] ERROR: ", message)
	quit(1)

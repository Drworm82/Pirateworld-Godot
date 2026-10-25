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

	controller.hull_hp = 0
	controller.dobloons_onboard = 3
	controller.force_state_for_debug(controller.State.SUNK)
	controller._refresh_ui()

	_expect(controller.current_state == controller.State.SUNK, "el naufragio mantiene el estado SUNK")
	_expect(not controller.can_transition(controller.State.PORT_IDLE), "SUNK no permite volver a PORT_IDLE")
	_expect(controller.cta_button.disabled, "la acción central está deshabilitada en SUNK")
	_expect(controller.cta_button.text.contains("NO RECUPERABLE"), "la interfaz indica que el barco no se puede recuperar")

	controller._on_cta_pressed()
	_expect(controller.current_state == controller.State.SUNK, "pulsar la acción no saca al jugador de SUNK")
	_expect(controller.hull_hp == 0, "el casco del barco hundido no se restaura")
	_expect(controller.dobloons_onboard == 3, "la acción no altera los doblones")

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
	printerr("[SUNK-TEST] ERROR: ", message)
	quit(1)

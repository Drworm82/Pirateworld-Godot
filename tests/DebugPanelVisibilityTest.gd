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
	var debug_panel: Control = main_scene.get_node_or_null("UI/DebugPanel")
	if controller == null:
		_fail("falta FSMController")
		return
	if debug_panel == null:
		_fail("falta UI/DebugPanel")
		return

	controller._configure_debug_panel()
	_expect(
		debug_panel.visible == OS.has_feature("editor"),
		"DEBUG FSM visible solo cuando está presente la feature editor"
	)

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
	printerr("[S5-8-TEST] ERROR: ", message)
	quit(1)

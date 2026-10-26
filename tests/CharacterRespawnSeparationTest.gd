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
	var respawn_controller = main_scene.get_node_or_null("CharacterRespawnController")
	_expect(controller != null, "Main incluye FSMController")
	_expect(respawn_controller != null, "Main incluye CharacterRespawnController independiente")
	if controller == null or respawn_controller == null:
		quit(1)
		return

	controller.request_state(controller.State.PORT_IDLE, {"test": true})
	var player: CharacterBody2D = respawn_controller.player
	_expect(is_instance_valid(player), "el personaje aparece al entrar en puerto")
	if not is_instance_valid(player):
		quit(1)
		return
	_expect(player.position == Vector2(640.0, 360.0), "se usa el punto de respawn provisional")

	player.position = Vector2(200.0, 150.0)
	controller.request_state(controller.State.PORT_TRAVEL, {"test": true})
	_expect(is_instance_valid(respawn_controller.player), "el personaje no se elimina al salir de PORT_IDLE")
	_expect(respawn_controller.player == player, "se conserva la misma instancia del personaje durante el viaje")
	_expect(player.position == Vector2(200.0, 150.0), "el cambio de estado del barco no mueve al personaje por sí solo")

	controller.hull_hp = 0
	controller.dobloons_onboard = 7
	controller.force_state_for_debug(controller.State.SUNK)
	_expect(controller.current_state == controller.State.SUNK, "el barco permanece hundido")
	_expect(is_instance_valid(respawn_controller.player), "el personaje sigue existiendo tras el naufragio")
	_expect(player.position == Vector2(640.0, 360.0), "el naufragio reaparece al personaje en el punto provisional")
	_expect(not controller.can_transition(controller.State.PORT_IDLE), "SUNK no permite volver directamente a puerto")
	_expect(controller.cta_button.disabled, "la CTA está deshabilitada en SUNK")
	_expect(controller.cta_button.text.contains("ASTILLERO"), "la CTA indica reparación en astillero")

	controller._on_cta_pressed()
	_expect(controller.current_state == controller.State.SUNK, "la CTA no recupera el barco hundido")
	_expect(controller.hull_hp == 0 and controller.dobloons_onboard == 7, "la CTA no altera casco ni doblones al hundirse")

	respawn_controller.respawn_player(Vector2(320.0, 240.0))
	_expect(controller.current_state == controller.State.SUNK, "el respawn independiente no cambia el estado del barco")
	_expect(player.position == Vector2(320.0, 240.0), "el controlador permite solicitar respawn en otra posición")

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
	printerr("[CHARACTER-RESPAWN-TEST] ERROR: ", message)
	quit(1)

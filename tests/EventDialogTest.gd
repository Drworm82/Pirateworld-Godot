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

	controller.request_state(controller.State.PORT_IDLE, {"test": true})
	controller.request_state(controller.State.PORT_TRAVEL, {"test": true})
	controller.travel_elapsed = 12.0

	# A non-combat event shows no decision selector.
	controller._event_data = {
		"id": "test_storm",
		"type": "storm",
		"title": "Tormenta",
		"description": "Una tormenta golpea el casco.",
		"effects": {"hull_damage": 1}
	}
	controller._event_effects_applied = false
	controller.request_state(controller.State.EVENT, {"test": true})
	controller._show_event_dialog()
	await process_frame
	_expect(not controller.event_choice_option.visible, "evento no combatiente oculta el selector")
	_expect(controller.event_choice_option.item_count == 0, "evento no combatiente no carga opciones")
	var paused_elapsed: float = controller.travel_elapsed
	await create_timer(0.2).timeout
	_expect(controller.current_state == controller.State.EVENT, "el evento mantiene el estado EVENT mientras se resuelve")
	_expect(is_equal_approx(controller.travel_elapsed, paused_elapsed), "el tiempo del viaje no avanza durante el evento")
	controller.event_dialog.hide()

	# Combat events expose the choice selector and resume travel after resolution.
	controller._event_data = {
		"id": "test_combat",
		"type": "combat",
		"title": "Combate",
		"description": "Un barco hostil se acerca.",
		"effects": {"hull_damage": 10},
		"choices": [
			{"id": "fight", "label": "Enfrentar", "effects": {"hull_damage": 2}},
			{"id": "flee", "label": "Escapar", "effects": {"hull_damage": 0}}
		]
	}
	controller._event_effects_applied = false
	controller._show_event_dialog()
	await process_frame
	_expect(controller.event_choice_option.visible, "evento de combate muestra el selector")
	_expect(controller.event_choice_option.item_count == 2, "evento de combate carga sus opciones")
	controller.event_choice_option.select(1)
	controller.event_choice_option.item_selected.emit(1)
	_expect(controller.resolve_event(controller.State.PORT_TRAVEL, {"choice_id": "flee"}), "resolución de combate reanuda el viaje")
	_expect(controller.current_state == controller.State.PORT_TRAVEL, "el estado vuelve a PORT_TRAVEL")
	_expect(is_equal_approx(controller.travel_elapsed, paused_elapsed), "la resolución conserva el progreso del viaje")
	controller.event_dialog.hide()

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
	printerr("[S5-6-TEST] ERROR: ", message)
	quit(1)

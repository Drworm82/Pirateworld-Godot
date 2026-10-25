extends SceneTree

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

	# Event-level effects apply once for events without choices.
	controller.hull_hp = 100
	controller.dobloons_onboard = 20
	controller._event_data = {
		"id": "test_storm",
		"effects": {"hull_damage": 8, "doubloons_delta": 3}
	}
	controller._event_effects_applied = false
	controller.request_state(controller.State.EVENT, {"test": true})
	_expect(controller.resolve_event(controller.State.PORT_TRAVEL), "evento sin opciones se resuelve")
	_expect(controller.hull_hp == 92, "daño de casco aplicado")
	_expect(controller.dobloons_onboard == 23, "delta positivo de doblones aplicado")
	# Re-enter EVENT with the applied flag set to exercise the duplicate-effects guard.
	controller.request_state(controller.State.EVENT, {"test": "duplicate_guard"})
	controller._event_effects_applied = true
	_expect(not controller.resolve_event(controller.State.PORT_TRAVEL), "no se permite aplicar efectos dos veces")
	controller.request_state(controller.State.PORT_TRAVEL, {"test": "continue_after_duplicate_guard"})

	# When choices exist, selected-choice effects replace event-level defaults.
	controller._event_data = {
		"id": "test_combat",
		"effects": {"hull_damage": 10, "doubloons_delta": -3},
		"choices": [
			{"id": "fight", "label": "Enfrentar", "effects": {"hull_damage": 5, "doubloons_delta": -2}},
			{"id": "flee", "label": "Escapar", "effects": {"hull_damage": 0, "doubloons_delta": -1}}
		]
	}
	controller._event_effects_applied = false
	controller.request_state(controller.State.EVENT, {"test": true})
	_expect(controller.resolve_event(controller.State.PORT_TRAVEL, {"choice_id": "flee"}), "opción válida se resuelve")
	_expect(controller.hull_hp == 92, "la opción ignora el daño general del evento")
	_expect(controller.dobloons_onboard == 22, "solo se aplica el delta de la opción elegida")

	# Invalid choices must not change state or resources.
	controller._event_data = {
		"id": "test_invalid_choice",
		"effects": {"hull_damage": 50, "doubloons_delta": -10},
		"choices": [
			{"id": "a", "label": "A", "effects": {"hull_damage": 1}},
			{"id": "b", "label": "B", "effects": {"hull_damage": 2}}
		]
	}
	controller._event_effects_applied = false
	controller.request_state(controller.State.EVENT, {"test": true})
	var hull_before: int = controller.hull_hp
	var doubloons_before: int = controller.dobloons_onboard
	_expect(not controller.resolve_event(controller.State.PORT_TRAVEL, {"choice_id": "missing"}), "opción desconocida rechazada")
	_expect(controller.current_state == controller.State.EVENT, "evento permanece abierto si la opción es inválida")
	_expect(controller.hull_hp == hull_before and controller.dobloons_onboard == doubloons_before, "opción inválida no altera recursos")

	# Lethal damage clamps hull at zero and transitions to SUNK.
	controller._event_data = {
		"id": "test_sunk",
		"effects": {"hull_damage": 999, "doubloons_delta": -999}
	}
	controller._event_effects_applied = false
	_expect(controller.resolve_event(controller.State.PORT_TRAVEL), "evento letal se resuelve")
	_expect(controller.hull_hp == 0, "casco no baja de cero")
	_expect(controller.dobloons_onboard == 0, "doblones no bajan de cero")
	_expect(controller.current_state == controller.State.SUNK, "daño letal lleva a SUNK")

	print("RESULTADO: %s (%d fallos)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


var _failures := 0


func _expect(condition: bool, message: String) -> void:
	if condition:
		print("OK: ", message)
	else:
		_failures += 1
		push_error("FALLO: " + message)


func _fail(message: String) -> void:
	printerr("[S5-5-TEST] ERROR: ", message)
	quit(1)

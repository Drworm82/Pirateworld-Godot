extends SceneTree

const EVENT_SCHEMA_SCRIPT = preload("res://scripts/EventSchema.gd")

var _failures := 0


func _initialize() -> void:
	var base := {
		"id": "e1",
		"type": "storm",
		"title": "Tormenta",
		"description": "Evento de prueba",
		"trigger_chance": 0.1,
		"risk_level": "low"
	}
	var combat_base := _with(base, {"type": "combat"})
	var choices := [
		{"id": "a", "label": "Opción A"},
		{"id": "b", "label": "Opción B"}
	]

	_expect_ok("evento antiguo sin campos opcionales", base)
	_expect_ok("effects válidos", _with(base, {"effects": {"hull_damage": 5, "doubloons_delta": -2}}))
	_expect_ok("effects vacío", _with(base, {"effects": {}}))
	_expect_ok("float entero", _with(base, {"effects": {"hull_damage": 5.0}}))
	_expect_ok("auto_resolve true", _with(base, {"auto_resolve": true}))
	_expect_ok("choices sin auto_resolve explícito", _with(combat_base, {"choices": choices}))
	_expect_ok("choices con auto_resolve false", _with(combat_base, {"auto_resolve": false, "choices": choices}))

	_expect_fail("evento no Dictionary", null)
	_expect_fail("effects no Dictionary", _with(base, {"effects": 3}))
	_expect_fail("clave desconocida en effects", _with(base, {"effects": {"hul_damage": 1}}))
	_expect_fail("daño negativo", _with(base, {"effects": {"hull_damage": -1}}))
	_expect_fail("daño decimal", _with(base, {"effects": {"hull_damage": 2.5}}))
	_expect_fail("daño texto", _with(base, {"effects": {"hull_damage": "5"}}))
	_expect_fail("doblones decimales", _with(base, {"effects": {"doubloons_delta": 0.5}}))
	_expect_fail("choices solo se permite en combate", _with(base, {"choices": choices}))
	_expect_fail("choices no Array", _with(combat_base, {"choices": "x"}))
	_expect_fail("una sola opción", _with(combat_base, {"choices": [{"id": "a", "label": "A"}]}))
	_expect_fail("id repetido", _with(combat_base, {"choices": [{"id": "a", "label": "A"}, {"id": "a", "label": "B"}]}))
	_expect_fail("opción sin label", _with(combat_base, {"choices": [{"id": "a", "label": "A"}, {"id": "b"}]}))
	_expect_fail("label vacío", _with(combat_base, {"choices": [{"id": "a", "label": " "}, {"id": "b", "label": "B"}]}))
	_expect_fail("opción con effects inválido", _with(combat_base, {"choices": [{"id": "a", "label": "A", "effects": {"hull_damage": -1}}, {"id": "b", "label": "B"}]}))
	_expect_fail("auto_resolve no booleano", _with(base, {"auto_resolve": "sí"}))
	_expect_fail("auto_resolve true con choices", _with(combat_base, {"auto_resolve": true, "choices": choices}))
	_expect_fail("auto_resolve false sin choices", _with(combat_base, {"auto_resolve": false}))

	var data := GameData.load_state()
	if data.is_empty():
		_fail("game_state.json no carga")
	else:
		_expect(data["events"].size() == 3, "game_state.json contiene 3 eventos")
		_expect(data["events"][0].get("auto_resolve", false) == true, "tormenta configurada para auto-resolución")
		_expect(data["events"][2].get("choices", []).size() == 2, "combate contiene dos opciones")

	print("RESULTADO: %s (%d fallos)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _with(base: Dictionary, extra: Dictionary) -> Dictionary:
	var result := base.duplicate(true)
	result.merge(extra, true)
	return result


func _expect_ok(label: String, event_data: Variant) -> void:
	var error_message := EVENT_SCHEMA_SCRIPT.validate_event(event_data)
	if not error_message.is_empty():
		_fail("%s: esperaba válido, recibió %s" % [label, error_message])
	else:
		print("OK: ", label)


func _expect_fail(label: String, event_data: Variant) -> void:
	if EVENT_SCHEMA_SCRIPT.validate_event(event_data).is_empty():
		_fail("%s: esperaba rechazo, pasó" % label)
	else:
		print("OK: rechazado - ", label)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_fail(message)
	else:
		print("OK: ", message)


func _fail(message: String) -> void:
	_failures += 1
	push_error("FALLO: " + message)

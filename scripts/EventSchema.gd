class_name EventSchema
extends RefCounted

const EFFECT_KEYS := ["hull_damage", "doubloons_delta"]


static func validate_event(event_data: Variant) -> String:
	if typeof(event_data) != TYPE_DICTIONARY:
		return "evento no es un Dictionary"

	var event_id: String = str(event_data.get("id", "?"))
	var choices_count := 0

	if event_data.has("effects"):
		var effects_error := _validate_effects(event_data["effects"])
		if not effects_error.is_empty():
			return "%s: effects: %s" % [event_id, effects_error]

	if event_data.has("choices"):
		if str(event_data.get("type", "")) != "combat":
			return "%s: choices solo está permitido en eventos de combate" % event_id
		var choices: Variant = event_data["choices"]
		if typeof(choices) != TYPE_ARRAY:
			return "%s: choices debe ser una lista" % event_id
		choices_count = choices.size()
		if choices_count < 2:
			return "%s: choices requiere al menos 2 opciones" % event_id

		var seen_ids: Dictionary = {}
		for choice in choices:
			if typeof(choice) != TYPE_DICTIONARY:
				return "%s: opción inválida en choices" % event_id

			var choice_id: Variant = choice.get("id")
			if typeof(choice_id) != TYPE_STRING or str(choice_id).strip_edges().is_empty():
				return "%s: opción sin id válido" % event_id
			if seen_ids.has(choice_id):
				return "%s: id de opción repetido '%s'" % [event_id, choice_id]
			seen_ids[choice_id] = true

			var label: Variant = choice.get("label")
			if typeof(label) != TYPE_STRING or str(label).strip_edges().is_empty():
				return "%s: opción '%s' sin label" % [event_id, choice_id]

			if choice.has("effects"):
				var choice_effects_error := _validate_effects(choice["effects"])
				if not choice_effects_error.is_empty():
					return "%s: opción '%s': %s" % [event_id, choice_id, choice_effects_error]

	if event_data.has("auto_resolve"):
		var auto_resolve: Variant = event_data["auto_resolve"]
		if typeof(auto_resolve) != TYPE_BOOL:
			return "%s: auto_resolve debe ser booleano" % event_id
		if auto_resolve and choices_count > 0:
			return "%s: auto_resolve=true es incompatible con choices" % event_id
		if not auto_resolve and choices_count == 0:
			return "%s: auto_resolve=false requiere choices" % event_id

	return ""


static func _validate_effects(effects: Variant) -> String:
	if typeof(effects) != TYPE_DICTIONARY:
		return "effects debe ser un Dictionary"

	for key in effects.keys():
		if key not in EFFECT_KEYS:
			return "clave desconocida '%s'" % str(key)

	if effects.has("hull_damage"):
		if not _is_whole_number(effects["hull_damage"]) or float(effects["hull_damage"]) < 0.0:
			return "hull_damage debe ser entero >= 0"

	if effects.has("doubloons_delta"):
		if not _is_whole_number(effects["doubloons_delta"]):
			return "doubloons_delta debe ser entero"

	return ""


static func _is_whole_number(value: Variant) -> bool:
	var value_type := typeof(value)
	if value_type == TYPE_INT:
		return true
	if value_type == TYPE_FLOAT:
		return is_finite(float(value)) and float(value) == floor(float(value))
	return false

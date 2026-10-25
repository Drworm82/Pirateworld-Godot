extends RefCounted

## Selects the effects for a resolved event. Choice effects replace event defaults.
static func resolve_effects(event_data: Dictionary, choice_id: String = "") -> Dictionary:
	var choices: Variant = event_data.get("choices", [])
	if typeof(choices) == TYPE_ARRAY and not choices.is_empty():
		if choice_id.is_empty():
			return {"ok": false, "error": "choice_required"}
		for choice in choices:
			if typeof(choice) == TYPE_DICTIONARY and str(choice.get("id", "")) == choice_id:
				var selected_effects: Variant = choice.get("effects", {})
				if typeof(selected_effects) != TYPE_DICTIONARY:
					return {"ok": false, "error": "invalid_choice_effects"}
				return {"ok": true, "effects": selected_effects.duplicate(true)}
		return {"ok": false, "error": "unknown_choice"}

	if not choice_id.is_empty():
		return {"ok": false, "error": "choice_not_available"}
	var event_effects: Variant = event_data.get("effects", {})
	if typeof(event_effects) != TYPE_DICTIONARY:
		return {"ok": false, "error": "invalid_event_effects"}
	return {"ok": true, "effects": event_effects.duplicate(true)}

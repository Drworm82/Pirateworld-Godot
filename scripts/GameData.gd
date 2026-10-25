class_name GameData
extends RefCounted

const EVENT_SCHEMA_SCRIPT = preload("res://scripts/EventSchema.gd")
## Loads and validates the local prototype data. This class does not modify the FSM.

const DEFAULT_PATH := "res://data/game_state.json"
const VALID_STATES := [
	"FIRST_TIME_GPS", "PORT_IDLE", "PORT_TRAVEL", "PAUSED_AT_SEA",
	"EVENT", "ADRIFT", "SUNK"
]
const VALID_RISKS := ["low", "medium", "high"]
const VALID_EVENT_TYPES := ["storm", "wreck", "combat"]
const SHIP_KEYS := ["hull_hp", "hull_max", "dobloons_onboard", "risk_level", "eta_seconds"]
const DEST_KEYS := ["id", "name", "travel_seconds", "cost"]
const EVENT_KEYS := ["id", "type", "title", "description", "trigger_chance", "risk_level"]


static func load_state(path: String = DEFAULT_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("GameData: no existe %s" % path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("GameData: no se pudo abrir %s (error %d)" % [path, FileAccess.get_open_error()])
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("GameData: JSON inválido o raíz no es un objeto en %s" % path)
		return {}
	if not _validate(parsed):
		return {}
	return parsed


static func _has_keys(value: Variant, keys: Array) -> bool:
	if typeof(value) != TYPE_DICTIONARY:
		return false
	for key in keys:
		if not value.has(key):
			return false
	return true


static func _is_nonempty_string(value: Variant) -> bool:
	return typeof(value) == TYPE_STRING and not str(value).strip_edges().is_empty()


static func _validate_list(value: Variant, keys: Array, label: String) -> bool:
	if typeof(value) != TYPE_ARRAY or value.is_empty():
		push_error("GameData: '%s' debe ser una lista no vacía" % label)
		return false
	var seen_ids: Dictionary = {}
	for index in range(value.size()):
		var item: Variant = value[index]
		if not _has_keys(item, keys):
			push_error("GameData: entrada %d inválida en '%s'; faltan claves o no es objeto" % [index, label])
			return false
		var item_id: Variant = item.get("id")
		if not _is_nonempty_string(item_id):
			push_error("GameData: '%s' entrada %d necesita un id de texto no vacío" % [label, index])
			return false
		if seen_ids.has(item_id):
			push_error("GameData: id duplicado '%s' en '%s'" % [item_id, label])
			return false
		seen_ids[item_id] = true
	return true


static func _validate(data: Dictionary) -> bool:
	if not _has_keys(data, ["current_state", "destination_id", "ship", "destinations", "events"]):
		push_error("GameData: faltan claves raíz obligatorias")
		return false

	if typeof(data.current_state) != TYPE_STRING or data.current_state not in VALID_STATES:
		push_error("GameData: current_state no corresponde a un estado FSM válido")
		return false
	if typeof(data.destination_id) != TYPE_STRING:
		push_error("GameData: destination_id debe ser texto")
		return false

	var ship: Variant = data.ship
	if not _has_keys(ship, SHIP_KEYS):
		push_error("GameData: 'ship' incompleto")
		return false
	for key in ["hull_hp", "hull_max", "dobloons_onboard", "eta_seconds"]:
		if typeof(ship[key]) != TYPE_INT and typeof(ship[key]) != TYPE_FLOAT:
			push_error("GameData: ship.%s debe ser numérico" % key)
			return false
	if float(ship.hull_max) <= 0 or float(ship.hull_hp) < 0 or float(ship.hull_hp) > float(ship.hull_max):
		push_error("GameData: hull_hp debe estar entre 0 y hull_max; hull_max debe ser mayor que 0")
		return false
	if float(ship.dobloons_onboard) < 0 or float(ship.eta_seconds) < 0:
		push_error("GameData: doblones y ETA no pueden ser negativos")
		return false
	if typeof(ship.risk_level) != TYPE_STRING or ship.risk_level not in VALID_RISKS:
		push_error("GameData: ship.risk_level debe ser low, medium o high")
		return false
	if ship.has("speed") and typeof(ship.speed) != TYPE_INT and typeof(ship.speed) != TYPE_FLOAT:
		push_error("GameData: ship.speed debe ser numérico cuando está presente")
		return false

	# Optional boat-class configuration preserves compatibility with older S2 data.
	if ship.has("boat_type") or data.has("boat_types"):
		if not ship.has("boat_type") or typeof(ship.boat_type) != TYPE_STRING or str(ship.boat_type).is_empty():
			push_error("GameData: ship.boat_type debe identificar una clase de barco")
			return false
		if not data.has("boat_types") or typeof(data.boat_types) != TYPE_DICTIONARY or data.boat_types.is_empty():
			push_error("GameData: boat_types debe ser un objeto no vacío")
			return false
		if not data.boat_types.has(ship.boat_type):
			push_error("GameData: ship.boat_type no existe en boat_types")
			return false
		for boat_id in data.boat_types:
			var boat: Variant = data.boat_types[boat_id]
			if typeof(boat) != TYPE_DICTIONARY or not boat.has("name") or not _is_nonempty_string(boat.name):
				push_error("GameData: cada clase de barco necesita un name no vacío")
				return false
			if not boat.has("speed") or (typeof(boat.speed) != TYPE_INT and typeof(boat.speed) != TYPE_FLOAT) or float(boat.speed) <= 0.0:
				push_error("GameData: la velocidad de cada clase de barco debe ser numérica y mayor que cero")
				return false

	if not _validate_list(data.destinations, DEST_KEYS, "destinations"):
		return false
	if data.has("origin_id"):
		if not _is_nonempty_string(data.origin_id):
			push_error("GameData: origin_id debe ser texto no vacío cuando está presente")
			return false
		var origin_found := false
		for candidate in data.destinations:
			if candidate.id == data.origin_id:
				origin_found = true
				break
		if not origin_found:
			push_error("GameData: origin_id no existe en destinations: %s" % data.origin_id)
			return false
	for destination in data.destinations:
		if not _is_nonempty_string(destination.get("name")):
			push_error("GameData: cada destino necesita name no vacío")
			return false
		if typeof(destination.travel_seconds) != TYPE_INT and typeof(destination.travel_seconds) != TYPE_FLOAT:
			push_error("GameData: travel_seconds debe ser numérico")
			return false
		if typeof(destination.cost) != TYPE_INT and typeof(destination.cost) != TYPE_FLOAT:
			push_error("GameData: cost debe ser numérico")
			return false
		if float(destination.travel_seconds) <= 0 or float(destination.cost) < 0:
			push_error("GameData: travel_seconds debe ser > 0 y cost >= 0")
			return false
		for coordinate in ["x", "y"]:
			if destination.has(coordinate) and typeof(destination[coordinate]) != TYPE_INT and typeof(destination[coordinate]) != TYPE_FLOAT:
				push_error("GameData: coordenada %s debe ser numérica cuando está presente" % coordinate)
				return false

	if data.destination_id != "":
		var destination_found := false
		for destination in data.destinations:
			if destination.id == data.destination_id:
				destination_found = true
				break
		if not destination_found:
			push_error("GameData: destination_id '%s' no existe en destinations" % data.destination_id)
			return false

	if not _validate_list(data.events, EVENT_KEYS, "events"):
		return false
	for event_data in data.events:
		var event_schema_error: String = EVENT_SCHEMA_SCRIPT.validate_event(event_data)
		if not event_schema_error.is_empty():
			push_error("GameData: %s" % event_schema_error)
			return false
	for event_data in data.events:
		for key in ["type", "title", "description"]:
			if not _is_nonempty_string(event_data.get(key)):
				push_error("GameData: cada evento necesita '%s' no vacío" % key)
				return false
		if event_data.type not in VALID_EVENT_TYPES:
			push_error("GameData: tipo de evento no válido '%s'" % event_data.type)
			return false
		if typeof(event_data.trigger_chance) != TYPE_INT and typeof(event_data.trigger_chance) != TYPE_FLOAT:
			push_error("GameData: trigger_chance debe ser numérico")
			return false
		if float(event_data.trigger_chance) < 0.0 or float(event_data.trigger_chance) > 1.0:
			push_error("GameData: trigger_chance debe estar entre 0 y 1")
			return false
		if typeof(event_data.risk_level) != TYPE_STRING or event_data.risk_level not in VALID_RISKS:
			push_error("GameData: risk_level de evento debe ser low, medium o high")
			return false

	return true

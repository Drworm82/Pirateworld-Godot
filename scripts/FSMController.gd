class_name FSMController
extends Node

const PLAYER_SCENE: PackedScene = preload("res://Player.tscn")
const EVENT_EFFECTS_SCRIPT = preload("res://scripts/EventEffects.gd")

## Local prototype FSM. Economic effects are mock data only; the server will own them later.
signal state_changed(old_state: State, new_state: State, data: Dictionary)
signal destination_requested
signal recovery_requested

enum State {
	FIRST_TIME_GPS,
	PORT_IDLE,
	PORT_TRAVEL,
	PAUSED_AT_SEA,
	EVENT,
	ADRIFT,
	SUNK
}

@onready var world: Node2D = get_node_or_null("../World") as Node2D
@onready var cta_button: Button = get_node_or_null("../UI/BottomNav/BottomHBox/CenterCTA") as Button
@onready var status_label: Label = get_node_or_null("../UI/TopBar/TopVBox/StatusLabel") as Label
@onready var hull_label: Label = get_node_or_null("../UI/TopBar/TopVBox/ShipStats/HullLabel") as Label
@onready var doubloons_label: Label = get_node_or_null("../UI/TopBar/TopVBox/ShipStats/DoubloonsLabel") as Label
@onready var eta_label: Label = get_node_or_null("../UI/TopBar/TopVBox/ShipStats/EtaLabel") as Label
@onready var risk_label: Label = get_node_or_null("../UI/TopBar/TopVBox/ShipStats/RiskLabel") as Label
@onready var destination_dialog: ConfirmationDialog = get_node_or_null("../UI/DestinationDialog") as ConfirmationDialog
@onready var destination_option: OptionButton = get_node_or_null("../UI/DestinationDialog/DestinationOption") as OptionButton
@onready var destination_help: Label = get_node_or_null("../UI/DestinationDialog/DestinationHelp") as Label
@onready var event_dialog: ConfirmationDialog = get_node_or_null("../UI/EventDialog") as ConfirmationDialog
@onready var trip_summary_dialog: AcceptDialog = get_node_or_null("../UI/TripSummaryDialog") as AcceptDialog
@onready var event_choice_option: OptionButton = get_node_or_null("../UI/EventDialog/EventChoiceOption") as OptionButton
@onready var debug_panel: Control = get_node_or_null("../UI/DebugPanel") as Control
@onready var force_event_button: Button = get_node_or_null("../UI/DebugPanel/DebugVBox/BtnForceEvent") as Button
@onready var force_adrift_button: Button = get_node_or_null("../UI/DebugPanel/DebugVBox/BtnForceAdrift") as Button
@onready var force_sunk_button: Button = get_node_or_null("../UI/DebugPanel/DebugVBox/BtnForceSunk") as Button

@export_range(5.0, 120.0, 1.0) var simulated_travel_seconds: float = 20.0
@export_range(1, 100, 1) var starting_doubloons: int = 20
@export_range(1, 100, 1) var emergency_doubloons: int = 5

var current_state: State = State.FIRST_TIME_GPS
var previous_state: State = State.FIRST_TIME_GPS
var dobloons_onboard: int = 20
var hull_hp: int = 100
var hull_max: int = 100
var travel_elapsed: float = 0.0
var last_consumed_tick: int = 0
var origin_id: String = ""
var _last_eta_second: int = -1
var event_triggered_this_trip: bool = false
var current_destination: Dictionary = {}
var map_destination_selected: bool = false
var destination_catalog: Array = []
var event_catalog: Array = []
var current_risk_level: String = "low"
var _event_data: Dictionary = {}
var _event_effects_applied: bool = false
var _log_sequence: int = 0
var _game_data: Dictionary = {}
var _player: CharacterBody2D
var trip_start_doubloons: int = 0
var trip_start_hull_hp: int = 100

const CTA := {
	State.FIRST_TIME_GPS: {"text": "⚓ CONFIGURAR GPS", "disabled": false},
	State.PORT_IDLE: {"text": "⚓ ZARPAR", "disabled": false},
	State.PORT_TRAVEL: {"text": "⏸ PAUSAR VIAJE", "disabled": false},
	State.PAUSED_AT_SEA: {"text": "▶ REANUDAR VIAJE", "disabled": false},
	State.EVENT: {"text": "⚠ EN EVENTO", "disabled": true},
	State.ADRIFT: {"text": "⚓ DERIVA: VER ANUNCIO (+5 🪙)", "disabled": false},
	State.SUNK: {"text": "💀 REPARAR BARCO Y VOLVER A PUERTO", "disabled": false}
}

const TRANSITIONS := {
	State.FIRST_TIME_GPS: [State.PORT_IDLE],
	State.PORT_IDLE: [State.PORT_TRAVEL],
	State.PORT_TRAVEL: [State.PAUSED_AT_SEA, State.PORT_IDLE, State.EVENT, State.ADRIFT, State.SUNK],
	State.PAUSED_AT_SEA: [State.PORT_TRAVEL, State.EVENT, State.ADRIFT, State.SUNK],
	State.EVENT: [State.PORT_TRAVEL, State.PAUSED_AT_SEA, State.ADRIFT, State.SUNK, State.PORT_IDLE],
	State.ADRIFT: [State.PORT_IDLE, State.PORT_TRAVEL, State.EVENT, State.SUNK],
	State.SUNK: [State.PORT_IDLE]
}


func _ready() -> void:
	_load_game_data()
	_configure_debug_panel()
	if not state_changed.is_connected(_on_fsm_state_changed):
		state_changed.connect(_on_fsm_state_changed)
	_log("BOOT", "FSM inicializando", {"scene": str(get_tree().current_scene.scene_file_path) if get_tree().current_scene else "unknown"})
	_connect_button(cta_button, _on_cta_pressed, "CenterCTA")
	_connect_button(force_event_button, _on_debug_event_pressed, "BtnForceEvent")
	_connect_button(force_adrift_button, _on_debug_adrift_pressed, "BtnForceAdrift")
	_connect_button(force_sunk_button, _on_debug_sunk_pressed, "BtnForceSunk")
	if destination_dialog:
		if not destination_dialog.confirmed.is_connected(_on_destination_confirmed):
			destination_dialog.confirmed.connect(_on_destination_confirmed)
		if not destination_dialog.canceled.is_connected(_on_destination_dialog_canceled):
			destination_dialog.canceled.connect(_on_destination_dialog_canceled)
		if destination_option and not destination_option.item_selected.is_connected(_on_destination_option_selected):
			destination_option.item_selected.connect(_on_destination_option_selected)
		_log("SIGNAL_CONNECTED", "DestinationDialog y selector conectados")
	else:
		_log("MISSING_NODE", "DestinationDialog no encontrado", {}, true)
	if event_dialog:
		if not event_dialog.confirmed.is_connected(_on_event_acknowledged):
			event_dialog.confirmed.connect(_on_event_acknowledged)
		_log("SIGNAL_CONNECTED", "EventDialog.confirmed conectado")
	else:
		_log("MISSING_NODE", "EventDialog no encontrado", {}, true)
	_populate_destination_options()
	_refresh_ui()
	_log("READY", "FSM lista", _snapshot())



func _configure_debug_panel() -> void:
	if debug_panel == null:
		return
	# El feature "editor" está presente al ejecutar desde el editor, no en builds exportados.
	debug_panel.visible = OS.has_feature("editor")


func _on_fsm_state_changed(_old_state: State, new_state: State, _data: Dictionary) -> void:
	_sync_player_for_state(new_state)


func _sync_player_for_state(state: State) -> void:
	if state == State.PORT_IDLE:
		if is_instance_valid(_player):
			return
		if world == null:
			_log("PLAYER_SPAWN_FAILED", "No se encontró World para instanciar al jugador", {}, true)
			return
		var instance := PLAYER_SCENE.instantiate() as CharacterBody2D
		if instance == null:
			_log("PLAYER_SPAWN_FAILED", "Player.tscn no instancia un CharacterBody2D", {}, true)
			return
		instance.position = Vector2(640.0, 360.0)
		world.add_child(instance)
		_player = instance
		_log("PLAYER_SPAWNED", "Jugador instanciado al entrar en PORT_IDLE", {"path": str(_player.get_path()), "position": {"x": 640, "y": 360}})
		return

	if is_instance_valid(_player):
		_player.queue_free()
		_player = null
		_log("PLAYER_DESPAWNED", "Jugador retirado al salir de PORT_IDLE", {"state": _state_name(state)})


func _load_game_data() -> void:
	_game_data = GameData.load_state()
	if _game_data.is_empty():
		_log("DATA_FALLBACK", "No se cargó game_state.json; se usan valores de respaldo", {}, true)
		dobloons_onboard = starting_doubloons
		hull_hp = 100
		hull_max = 100
		destination_catalog = [{"id": "port_a", "name": "Puerto A", "travel_seconds": simulated_travel_seconds, "cost": 0}]
		origin_id = "port_a"
		event_catalog = []
		current_risk_level = "low"
		return

	var ship: Dictionary = _game_data.get("ship", {})
	dobloons_onboard = int(ship.get("dobloons_onboard", starting_doubloons))
	hull_hp = int(ship.get("hull_hp", 100))
	hull_max = int(ship.get("hull_max", 100))
	current_risk_level = str(ship.get("risk_level", "low"))
	destination_catalog = _game_data.get("destinations", []).duplicate(true)
	origin_id = str(_game_data.get("origin_id", ""))
	if origin_id.is_empty() and not destination_catalog.is_empty():
		origin_id = str(destination_catalog[0].get("id", ""))
	event_catalog = _game_data.get("events", []).duplicate(true)
	_log("DATA_LOADED", "Datos de juego cargados desde JSON", {
		"ship": {"hull_hp": hull_hp, "hull_max": hull_max, "doubloons": dobloons_onboard, "risk_level": current_risk_level},
		"destinations": destination_catalog.size(),
		"events": event_catalog.size()
	})


func _populate_destination_options() -> void:
	if destination_option == null:
		_log("MISSING_NODE", "DestinationOption no encontrado; no se puede mostrar el selector", {}, true)
		return
	destination_option.clear()
	map_destination_selected = false
	for destination in destination_catalog:
		var destination_id := str(destination.get("id", ""))
		if destination_id == origin_id:
			continue
		destination_option.add_item(str(destination.get("name", destination_id if not destination_id.is_empty() else "Destino")))
		destination_option.set_item_metadata(destination_option.item_count - 1, destination_id)
	if destination_option.item_count > 0:
		destination_option.select(0)
		_update_destination_help()
		_log("DESTINATIONS_LOADED", "Selector de destinos poblado sin el puerto de origen", {"count": destination_option.item_count, "selected_id": _selected_destination_id(), "origin_id": origin_id})
	else:
		if destination_help:
			destination_help.text = "No hay otros puertos disponibles."
		_log("DESTINATIONS_EMPTY", "No hay destinos distintos del puerto de origen", {"origin_id": origin_id}, false, true)
		if destination_dialog:
			destination_dialog.dialog_text = "No hay otros puertos disponibles."


func _selected_destination_id() -> String:
	if destination_option == null or destination_option.selected < 0:
		return ""
	return str(destination_option.get_item_metadata(destination_option.selected))


func _selected_destination() -> Dictionary:
	var selected_id := _selected_destination_id()
	for destination in destination_catalog:
		if str(destination.get("id", "")) == selected_id:
			return destination
	return {}


func _on_destination_option_selected(_index: int) -> void:
	_update_destination_help()


func _update_destination_help() -> void:
	if destination_help == null:
		return
	var destination := _selected_destination()
	if destination.is_empty():
		destination_help.text = "Selecciona un destino disponible."
		return
	var duration := _calculate_travel_duration(destination)
	var estimated_cost := _estimate_travel_cost(duration)
	destination_help.text = "Duración estimada: %s · Costo estimado: %d doblones" % [_format_duration(duration), estimated_cost]


func _format_duration(duration: float) -> String:
	var seconds := maxi(0, int(ceil(duration)))
	var minutes := int(seconds / 60)
	var remaining_seconds := seconds % 60
	if minutes > 0:
		return "%d min %02d s" % [minutes, remaining_seconds]
	return "%d s" % seconds


func _estimate_travel_cost(duration: float) -> int:
	return maxi(0, int(ceil(maxf(0.0, duration) / 5.0)))


## Called by MacroMap when a port marker is clicked.
func select_destination_from_map(destination_id: String) -> bool:
	if current_state != State.PORT_IDLE:
		_log("MAP_SELECTION_IGNORED", "El mapa solo permite elegir destinos estando en puerto", {
			"destination_id": destination_id,
			"state": _state_name(current_state)
		})
		return false
	if destination_id == origin_id:
		_log("MAP_ORIGIN_CLICKED", "El puerto actual no puede elegirse como destino", {"origin_id": origin_id}, false, true)
		return false
	if destination_option == null:
		_log("MAP_SELECTION_FAILED", "No se encontró el selector de destinos", {}, true)
		return false
	for index in range(destination_option.item_count):
		if str(destination_option.get_item_metadata(index)) == destination_id:
			destination_option.select(index)
			map_destination_selected = true
			_log("MAP_DESTINATION_SELECTED", "Destino seleccionado directamente en el mapa", {
				"destination_id": destination_id,
				"name": _find_destination_by_id(destination_id).get("name", destination_id)
			})
			_refresh_ui()
			return true
	_log("MAP_SELECTION_FAILED", "El puerto no está disponible como destino", {"destination_id": destination_id}, false, true)
	return false


func _process(delta: float) -> void:
	# EVENT suspende la simulación del viaje: no avanza el tiempo ni consume doblones
	# hasta que el jugador resuelva el evento y volvamos a PORT_TRAVEL.
	if current_state != State.PORT_TRAVEL:
		return
	travel_elapsed += delta
	var eta_second := int(ceil(maxf(0.0, simulated_travel_seconds - travel_elapsed)))
	if eta_second != _last_eta_second:
		_last_eta_second = eta_second
		_refresh_ui()
	var expected_burn_tick := int(floor(travel_elapsed / 5.0))
	if expected_burn_tick > last_consumed_tick:
		var burn_amount := expected_burn_tick - last_consumed_tick
		last_consumed_tick = expected_burn_tick
		dobloons_onboard = maxi(0, dobloons_onboard - burn_amount)
		_log("FUEL_BURN", "Se consumieron doblones durante el viaje", {"burned": burn_amount, "remaining": dobloons_onboard, "elapsed": snappedf(travel_elapsed, 0.1), "consumed_tick": last_consumed_tick})
		_refresh_ui()
	if dobloons_onboard <= 0 and travel_elapsed < simulated_travel_seconds:
		_log("AUTO_TRIGGER", "Combustible agotado; se fuerza ADRIFT", {"reason": "FUEL_EMPTY"}, false, true)
		request_state(State.ADRIFT, {"reason": "FUEL_EMPTY"})
		return
	if not event_triggered_this_trip and travel_elapsed >= simulated_travel_seconds * 0.5:
		event_triggered_this_trip = true
		_event_data = _roll_catalog_event()
		_event_effects_applied = false
		if not _event_data.is_empty():
			current_risk_level = str(_event_data.get("risk_level", current_risk_level))
			_log("AUTO_TRIGGER", "Evento de catálogo activado al 50% del viaje", {"event": _event_data, "elapsed": snappedf(travel_elapsed, 0.1)})
			if request_state(State.EVENT, _event_data):
				if bool(_event_data.get("auto_resolve", false)):
					resolve_event(State.PORT_TRAVEL, {"result": "EVENT_AUTO_RESOLVED", "event_id": _event_data.get("id", "")})
				else:
					_show_event_dialog()
			return
		_log("EVENT_ROLL_EMPTY", "No se activó ningún evento en este viaje", {"elapsed": snappedf(travel_elapsed, 0.1)})
	if travel_elapsed >= simulated_travel_seconds:
		# Charge the final partial five-second interval so actual trip consumption
		# matches ceil(duration / 5), including routes that end between ticks.
		var required_ticks := _estimate_travel_cost(simulated_travel_seconds)
		if last_consumed_tick < required_ticks:
			var final_burn := required_ticks - last_consumed_tick
			last_consumed_tick = required_ticks
			dobloons_onboard = maxi(0, dobloons_onboard - final_burn)
			_log("FUEL_BURN", "Se consumió el intervalo final de navegación", {"burned": final_burn, "remaining": dobloons_onboard, "consumed_tick": last_consumed_tick})
			_refresh_ui()
		var completed_elapsed := snappedf(travel_elapsed, 0.1)
		var completed_destination := current_destination.duplicate(true)
		var trip_net_doubloons := dobloons_onboard - trip_start_doubloons
		var trip_hull_damage := maxi(0, trip_start_hull_hp - hull_hp)
		if not str(completed_destination.get("id", "")).is_empty():
			origin_id = str(completed_destination.get("id", ""))
		travel_elapsed = 0.0
		event_triggered_this_trip = false
		current_destination = {}
		last_consumed_tick = 0
		current_risk_level = str(_game_data.get("ship", {}).get("risk_level", "low"))
		# The old destination is now the origin; refresh choices so it cannot remain selected.
		_populate_destination_options()
		_log("TRAVEL_COMPLETED", "Viaje completado; llegada a puerto", {
			"elapsed_seconds": completed_elapsed,
			"destination_id": completed_destination.get("id", ""),
			"destination_name": completed_destination.get("name", "")
		})
		request_state(State.PORT_IDLE, {"result": "DESTINATION_REACHED", "destination": completed_destination.get("id", "")})
		_show_trip_summary(completed_elapsed, completed_destination, trip_net_doubloons, trip_hull_damage)


func _show_trip_summary(duration: float, destination: Dictionary, net_doubloons: int, hull_damage: int) -> void:
	if trip_summary_dialog == null:
		_log("MISSING_NODE", "No se encontró TripSummaryDialog; resumen de viaje omitido", {}, true)
		return
	var destination_name := str(destination.get("name", destination.get("id", "Destino desconocido")))
	var net_sign := "+" if net_doubloons > 0 else ""
	trip_summary_dialog.title = "Resumen del viaje"
	trip_summary_dialog.dialog_text = "Llegada a %s\nDuración: %s\nDoblones netos: %s%d\nDaño al casco: %d" % [destination_name, _format_duration(duration), net_sign, net_doubloons, hull_damage]
	trip_summary_dialog.popup_centered()
	_log("TRIP_SUMMARY_SHOWN", "Resumen de viaje mostrado", {"destination_id": destination.get("id", ""), "duration_seconds": duration, "net_doubloons": net_doubloons, "hull_damage": hull_damage})


func _roll_catalog_event() -> Dictionary:
	var roll := randf()
	var cumulative_chance := 0.0
	for event_data in event_catalog:
		cumulative_chance += clampf(float(event_data.get("trigger_chance", 0.0)), 0.0, 1.0)
		if roll < cumulative_chance:
			return event_data.duplicate(true)
	return {}


func can_transition(to_state: State) -> bool:
	return to_state != current_state and TRANSITIONS.has(current_state) and to_state in TRANSITIONS[current_state]


func request_state(to_state: State, data: Dictionary = {}) -> bool:
	if not can_transition(to_state):
		_log("TRANSITION_REJECTED", "Transición no permitida", {"from": _state_name(current_state), "to": _state_name(to_state), "data": data}, true)
		return false
	var old_state := current_state
	previous_state = old_state
	current_state = to_state
	_log("STATE_CHANGED", "Transición de estado", {"from": _state_name(old_state), "to": _state_name(current_state), "data": data})
	state_changed.emit(old_state, current_state, data)
	_refresh_ui()
	return true


func resolve_event(next_state: State, data: Dictionary = {}) -> bool:
	if current_state != State.EVENT:
		_log("EVENT_RESOLVE_REJECTED", "Se intentó resolver un evento fuera del estado EVENT", {"requested_next_state": _state_name(next_state)}, true)
		return false
	if _event_effects_applied:
		_log("EVENT_RESOLVE_REJECTED", "Los efectos de este evento ya fueron aplicados", {"event_id": _event_data.get("id", "")}, false, true)
		return false
	var choice_id := str(data.get("choice_id", ""))
	var effect_result: Dictionary = EVENT_EFFECTS_SCRIPT.resolve_effects(_event_data, choice_id)
	if not bool(effect_result.get("ok", false)):
		_log("EVENT_RESOLVE_REJECTED", "No se pudo resolver el efecto del evento", {
			"event_id": _event_data.get("id", ""),
			"reason": effect_result.get("error", "unknown"),
			"choice_id": choice_id
		}, false, true)
		return false
	var effects: Dictionary = effect_result.get("effects", {})
	var hull_damage := int(effects.get("hull_damage", 0))
	var doubloons_delta := int(effects.get("doubloons_delta", 0))
	hull_hp = maxi(0, hull_hp - hull_damage)
	dobloons_onboard = maxi(0, dobloons_onboard + doubloons_delta)
	_event_effects_applied = true
	_log("EVENT_EFFECTS_APPLIED", "Efectos del evento aplicados", {
		"event_id": _event_data.get("id", ""),
		"choice_id": choice_id,
		"hull_damage": hull_damage,
		"hull_hp": hull_hp,
		"doubloons_delta": doubloons_delta,
		"doubloons": dobloons_onboard
	})
	_refresh_ui()
	var resolved_state := State.SUNK if hull_hp <= 0 else next_state
	_log("EVENT_RESOLVED", "Evento resuelto", {"next_state": _state_name(resolved_state), "data": data})
	return request_state(resolved_state, data)


func force_state_for_debug(to_state: State) -> void:
	_log("DEBUG_ACTION", "Se solicitó forzar estado", {"target": _state_name(to_state), "source": "debug_panel"})
	if to_state == current_state:
		_log("DEBUG_NOOP", "El estado ya era el solicitado; no hubo transición", {"target": _state_name(to_state)})
		return
	if to_state == State.EVENT:
		_event_data = _pick_debug_event()
		_event_effects_applied = false
		if _event_data.is_empty():
			_event_data = _make_test_event()
	var old_state := current_state
	previous_state = old_state
	current_state = to_state
	var data := {"debug": true, "event": _event_data}
	_log("STATE_CHANGED", "Cambio de estado forzado por depuración", {"from": _state_name(old_state), "to": _state_name(current_state), "data": data})
	state_changed.emit(old_state, current_state, data)
	_refresh_ui()


func _pick_debug_event() -> Dictionary:
	if event_catalog.is_empty():
		return {}
	return event_catalog[0].duplicate(true)


func _on_debug_event_pressed() -> void:
	_log("BUTTON_PRESSED", "Forzar EVENT pulsado", {"button": str(force_event_button.get_path()) if force_event_button else "<missing>"})
	force_state_for_debug(State.EVENT)
	_show_event_dialog()


func _on_debug_adrift_pressed() -> void:
	_log("BUTTON_PRESSED", "Forzar ADRIFT pulsado", {"button": str(force_adrift_button.get_path()) if force_adrift_button else "<missing>"})
	force_state_for_debug(State.ADRIFT)


func _on_debug_sunk_pressed() -> void:
	_log("BUTTON_PRESSED", "Forzar SUNK pulsado", {"button": str(force_sunk_button.get_path()) if force_sunk_button else "<missing>"})
	force_state_for_debug(State.SUNK)


func _show_event_dialog() -> void:
	if not event_dialog:
		_log("MISSING_NODE", "No se puede mostrar EventDialog", {}, true)
		return
	event_dialog.title = str(_event_data.get("title", "Evento de altamar"))
	event_dialog.dialog_text = str(_event_data.get("description", "Evento de prueba."))
	event_dialog.ok_button_text = "Resolver combate" if _event_is_combat() else "Continuar"
	if event_choice_option:
		event_choice_option.clear()
		var choices: Array = _event_data.get("choices", []) if _event_is_combat() else []
		event_choice_option.visible = not choices.is_empty()
		for choice in choices:
			event_choice_option.add_item(str(choice.get("label", choice.get("id", "Opción"))))
			event_choice_option.set_item_metadata(event_choice_option.item_count - 1, str(choice.get("id", "")))
		if event_choice_option.item_count > 0:
			event_choice_option.select(0)
	event_dialog.popup_centered()
	_log("DIALOG_SHOWN", "EventDialog abierto", {"title": event_dialog.title, "visible": event_dialog.visible, "text": event_dialog.dialog_text, "is_combat": _event_is_combat(), "choice_count": event_choice_option.item_count if event_choice_option else 0})


func _event_is_combat() -> bool:
	return str(_event_data.get("type", "")) == "combat"


func _event_has_choices() -> bool:
	var choices: Variant = _event_data.get("choices", [])
	return _event_is_combat() and typeof(choices) == TYPE_ARRAY and not choices.is_empty()


func _on_cta_pressed() -> void:
	_log("BUTTON_PRESSED", "CTA central pulsado", {"state_before": _state_name(current_state), "button_text": cta_button.text if cta_button else "<missing>"})
	match current_state:
		State.FIRST_TIME_GPS:
			request_state(State.PORT_IDLE, {"setup": "LOCAL_GPS_MOCK"})
		State.PORT_IDLE:
			if map_destination_selected:
				map_destination_selected = false
				_log("MAP_DESTINATION_CONFIRMED", "Confirmando destino seleccionado desde el mapa", {"destination_id": _selected_destination_id()})
				_on_destination_confirmed()
			elif destination_dialog:
				destination_dialog.popup_centered()
				_log("DIALOG_SHOWN", "DestinationDialog abierto", {"visible": destination_dialog.visible, "title": destination_dialog.title})
			else:
				_log("SIGNAL_EMITTED", "destination_requested emitida: no existe DestinationDialog", {})
				destination_requested.emit()
		State.PORT_TRAVEL:
			request_state(State.PAUSED_AT_SEA)
		State.PAUSED_AT_SEA:
			request_state(State.PORT_TRAVEL)
		State.EVENT:
			_log("CTA_IGNORED", "CTA deshabilitado mientras hay evento")
			return
		State.ADRIFT:
			dobloons_onboard += emergency_doubloons
			# Resume the same voyage from its current progress. Time spent in ADRIFT
			# is not added to travel_elapsed because _process only advances at sea.
			# Keep last_consumed_tick so previously charged intervals are not charged again.
			_last_eta_second = -1
			current_risk_level = str(_game_data.get("ship", {}).get("risk_level", "low"))
			_log("MOCK_RECOVERY", "Combustible de emergencia simulado; travesía reanudada desde la posición actual", {
				"added_doubloons": emergency_doubloons,
				"balance": dobloons_onboard,
				"origin_id": origin_id,
				"destination_id": current_destination.get("id", ""),
				"travel_elapsed": travel_elapsed,
				"consumed_tick": last_consumed_tick
			})
			request_state(State.PORT_TRAVEL, {"result": "MOCK_EMERGENCY_FUEL", "resumed_at_elapsed": travel_elapsed})
		State.SUNK:
			hull_hp = mini(25, hull_max)
			dobloons_onboard = emergency_doubloons
			travel_elapsed = 0.0
			_last_eta_second = -1
			event_triggered_this_trip = false
			current_destination = {}
			current_risk_level = "low"
			_log("MOCK_RECOVERY", "Recuperación simulada del barco", {"hull_hp": hull_hp, "doubloons": dobloons_onboard})
			request_state(State.PORT_IDLE, {"result": "MOCK_RECOVERY"})
			recovery_requested.emit()
	_log("CTA_HANDLED", "CTA procesado", _snapshot())


func _find_destination_by_id(destination_id: String) -> Dictionary:
	for destination in destination_catalog:
		if str(destination.get("id", "")) == destination_id:
			return destination
	return {}


func _macro_route_distance(destination: Dictionary) -> float:
	var origin := _find_destination_by_id(origin_id)
	if origin.is_empty():
		return -1.0
	for key in ["x", "y"]:
		if not origin.has(key) or not destination.has(key):
			return -1.0
	var origin_position := Vector2(float(origin.get("x", 0.0)), float(origin.get("y", 0.0)))
	var destination_position := Vector2(float(destination.get("x", 0.0)), float(destination.get("y", 0.0)))
	return origin_position.distance_to(destination_position)


func _active_boat_speed() -> float:
	var ship: Dictionary = _game_data.get("ship", {})
	var boat_type := str(ship.get("boat_type", ""))
	var boat_types: Dictionary = _game_data.get("boat_types", {})
	if not boat_type.is_empty() and boat_types.has(boat_type):
		var configured_speed := float(boat_types[boat_type].get("speed", 0.0))
		if configured_speed > 0.0:
			return configured_speed
	return float(ship.get("speed", 0.0))


func _calculate_travel_duration(destination: Dictionary) -> float:
	var distance := _macro_route_distance(destination)
	var speed_value := _active_boat_speed()
	if distance >= 0.0 and speed_value > 0.0:
		if distance <= 0.0:
			return 0.0
		return maxf(0.001, snappedf(distance / speed_value, 0.001))
	return float(destination.get("travel_seconds", simulated_travel_seconds))


func _on_destination_confirmed() -> void:
	var destination := _selected_destination()
	map_destination_selected = false
	if destination.is_empty():
		_log("DESTINATION_REJECTED", "No hay un destino válido seleccionado", {"selected_id": _selected_destination_id()}, true)
		return
	var route_distance := _macro_route_distance(destination)
	if route_distance == 0.0:
		_log("DESTINATION_REJECTED", "El destino coincide con el puerto de origen", {"origin_id": origin_id, "destination_id": destination.get("id", "")}, false, true)
		if status_label:
			status_label.text = "Ya estás en ese puerto"
		return
	var duration := maxf(0.0, _calculate_travel_duration(destination))
	var estimated_cost := _estimate_travel_cost(duration)
	if dobloons_onboard < estimated_cost:
		_log("DESTINATION_REJECTED", "No hay doblones suficientes para completar la ruta estimada", {"destination_id": destination.id, "estimated_cost": estimated_cost, "balance": dobloons_onboard, "duration_seconds": duration}, false, true)
		if status_label:
			status_label.text = "Necesitas %d doblones; tienes %d" % [estimated_cost, dobloons_onboard]
		if destination_help:
			destination_help.text = "Saldo insuficiente: necesitas %d y tienes %d doblones." % [estimated_cost, dobloons_onboard]
		return
	current_destination = destination.duplicate(true)
	trip_start_doubloons = dobloons_onboard
	trip_start_hull_hp = hull_hp
	simulated_travel_seconds = duration
	travel_elapsed = 0.0
	last_consumed_tick = 0
	_last_eta_second = -1
	event_triggered_this_trip = false
	current_risk_level = str(_game_data.get("ship", {}).get("risk_level", "low"))
	_log("DESTINATION_SELECTED", "Destino seleccionado desde JSON", {
		"destination_id": current_destination.get("id", ""),
		"name": current_destination.get("name", ""),
		"travel_seconds": simulated_travel_seconds,
		"origin_id": origin_id,
		"route_distance": route_distance,
		"estimated_cost": estimated_cost,
		"remaining_doubloons": dobloons_onboard
	})
	request_state(State.PORT_TRAVEL, {"destination": current_destination.get("id", ""), "estimated_cost": estimated_cost})


func _on_destination_dialog_canceled() -> void:
	_log("DIALOG_CANCELED", "Selección de destino cancelada")


func _on_event_acknowledged() -> void:
	var resolution_data := {"result": "EVENT_ACKNOWLEDGED", "event_id": _event_data.get("id", "")}
	if _event_has_choices():
		if event_choice_option == null or event_choice_option.selected < 0:
			_log("EVENT_RESOLVE_REJECTED", "No hay una opción de combate seleccionada", {"event_id": _event_data.get("id", "")}, false, true)
			return
		resolution_data["choice_id"] = str(event_choice_option.get_item_metadata(event_choice_option.selected))
	_log("DIALOG_CONFIRMED", "EventDialog confirmado", {"event_id": _event_data.get("id", ""), "is_combat": _event_is_combat(), "choice_id": resolution_data.get("choice_id", "")})
	var resolved := resolve_event(State.PORT_TRAVEL, resolution_data)
	if resolved and event_dialog:
		event_dialog.hide()


func _make_test_event() -> Dictionary:
	return {
		"id": "TEST_EVENT_FALLBACK",
		"type": "storm",
		"title": "⚠ Evento de altamar",
		"description": "Evento de prueba de respaldo.",
		"risk_level": "medium"
	}


func _refresh_ui() -> void:
	if cta_button:
		var config: Dictionary = CTA.get(current_state, {"text": "⚓", "disabled": true})
		cta_button.text = str(config.text)
		cta_button.disabled = bool(config.disabled)
	if status_label:
		status_label.text = "Estado: " + _state_name(current_state)
	if hull_label:
		hull_label.text = "Casco %d/%d" % [hull_hp, hull_max]
	if doubloons_label:
		doubloons_label.text = "🪙 %d" % dobloons_onboard
	if eta_label:
		if current_state == State.PORT_TRAVEL:
			eta_label.text = "ETA %ds" % maxi(0, int(ceil(simulated_travel_seconds - travel_elapsed)))
		elif current_state == State.PAUSED_AT_SEA:
			eta_label.text = "Viaje pausado · %ds" % maxi(0, int(ceil(simulated_travel_seconds - travel_elapsed)))
		elif current_destination.size() > 0 and current_state in [State.EVENT, State.ADRIFT, State.SUNK]:
			eta_label.text = "ETA %ds" % maxi(0, int(ceil(simulated_travel_seconds - travel_elapsed)))
		else:
			eta_label.text = "ETA —"
	if risk_label:
		var risk_display := current_risk_level.to_upper()
		if current_state in [State.EVENT, State.ADRIFT, State.SUNK]:
			risk_display = "ALTO" if current_state in [State.ADRIFT, State.SUNK] else str(_event_data.get("risk_level", current_risk_level)).to_upper()
		risk_label.text = "Riesgo: " + risk_display
	_log("UI_REFRESHED", "HUD actualizado", _snapshot())


func _state_name(state: State) -> String:
	return State.keys()[int(state)]


func _log(event_type: String, message: String, details: Dictionary = {}, is_error: bool = false, is_warning: bool = false) -> void:
	_log_sequence += 1
	var entry := {
		"seq": _log_sequence,
		"time_sec": snappedf(Time.get_ticks_msec() / 1000.0, 0.001),
		"event": event_type,
		"state": _state_name(current_state),
		"message": message,
		"details": details
	}
	var line := "[PWLOG] " + JSON.stringify(entry)
	if is_error:
		push_error(line)
	elif is_warning:
		push_warning(line)
	else:
		print(line)


func _snapshot() -> Dictionary:
	return {
		"state": _state_name(current_state),
		"previous_state": _state_name(previous_state),
		"hull_hp": hull_hp,
		"hull_max": hull_max,
		"doubloons": dobloons_onboard,
		"travel_elapsed": snappedf(travel_elapsed, 0.1),
		"travel_seconds": simulated_travel_seconds,
		"destination_id": current_destination.get("id", ""),
		"origin_id": origin_id,
		"last_consumed_tick": last_consumed_tick,
		"risk_level": current_risk_level,
		"event_triggered_this_trip": event_triggered_this_trip,
		"cta_text": cta_button.text if cta_button else "<missing>",
		"cta_disabled": cta_button.disabled if cta_button else true,
		"status_text": status_label.text if status_label else "<missing>",
		"event_dialog_visible": event_dialog.visible if event_dialog else false,
		"destination_dialog_visible": destination_dialog.visible if destination_dialog else false
	}


func _connect_button(button: Button, callback: Callable, node_name: String) -> void:
	if button == null:
		_log("MISSING_NODE", "No se encontró el botón", {"node": node_name}, true)
		return
	if not button.pressed.is_connected(callback):
		button.pressed.connect(callback)
	_log("SIGNAL_CONNECTED", "Señal pressed conectada", {"node": node_name, "path": str(button.get_path()), "callback": callback.get_method()})

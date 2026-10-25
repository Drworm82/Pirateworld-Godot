class_name FSMController
extends Node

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

# Resolve scene nodes by their actual paths instead of exported Node properties.
# This avoids NodePath-to-Node assignment issues in the .tscn file.
@onready var cta_button: Button = get_node_or_null("../UI/BottomNav/BottomHBox/CenterCTA") as Button
@onready var status_label: Label = get_node_or_null("../UI/TopBar/TopVBox/StatusLabel") as Label
@onready var hull_label: Label = get_node_or_null("../UI/TopBar/TopVBox/ShipStats/HullLabel") as Label
@onready var doubloons_label: Label = get_node_or_null("../UI/TopBar/TopVBox/ShipStats/DoubloonsLabel") as Label
@onready var eta_label: Label = get_node_or_null("../UI/TopBar/TopVBox/ShipStats/EtaLabel") as Label
@onready var risk_label: Label = get_node_or_null("../UI/TopBar/TopVBox/ShipStats/RiskLabel") as Label
@onready var destination_dialog: ConfirmationDialog = get_node_or_null("../UI/DestinationDialog") as ConfirmationDialog
@onready var event_dialog: ConfirmationDialog = get_node_or_null("../UI/EventDialog") as ConfirmationDialog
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
var travel_elapsed: float = 0.0
var event_triggered_this_trip: bool = false
var _event_data: Dictionary = {}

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
	dobloons_onboard = starting_doubloons
	_connect_button(cta_button, _on_cta_pressed, "CenterCTA")
	_connect_button(force_event_button, _on_debug_event_pressed, "BtnForceEvent")
	_connect_button(force_adrift_button, _on_debug_adrift_pressed, "BtnForceAdrift")
	_connect_button(force_sunk_button, _on_debug_sunk_pressed, "BtnForceSunk")
	if destination_dialog and not destination_dialog.confirmed.is_connected(_on_destination_confirmed):
		destination_dialog.confirmed.connect(_on_destination_confirmed)
	if event_dialog and not event_dialog.confirmed.is_connected(_on_event_acknowledged):
		event_dialog.confirmed.connect(_on_event_acknowledged)
	_refresh_ui()


func _connect_button(button: Button, callback: Callable, node_name: String) -> void:
	if button == null:
		push_error("FSMController: no se encontró el nodo Button '%s'. Revisa la ruta en Main.tscn." % node_name)
		return
	if not button.pressed.is_connected(callback):
		button.pressed.connect(callback)
	print("FSMController: conectado ", node_name, " -> ", button.get_path())


func _process(delta: float) -> void:
	if current_state != State.PORT_TRAVEL:
		return
	travel_elapsed += delta
	# Prototype fuel burn: one doubloon every 5 simulated seconds.
	var expected_burn := int(floor(travel_elapsed / 5.0))
	var actual_burn := int(floor((travel_elapsed - delta) / 5.0))
	if expected_burn > actual_burn:
		dobloons_onboard = maxi(0, dobloons_onboard - (expected_burn - actual_burn))
	if dobloons_onboard <= 0:
		request_state(State.ADRIFT, {"reason": "FUEL_EMPTY"})
		return
	if not event_triggered_this_trip and travel_elapsed >= simulated_travel_seconds * 0.5:
		event_triggered_this_trip = true
		_event_data = _make_test_event()
		request_state(State.EVENT, _event_data)
		_show_event_dialog()


func can_transition(to_state: State) -> bool:
	return to_state != current_state and TRANSITIONS.has(current_state) and to_state in TRANSITIONS[current_state]


func request_state(to_state: State, data: Dictionary = {}) -> bool:
	if not can_transition(to_state):
		push_warning("FSM: transición no permitida %s -> %s" % [State.keys()[current_state], State.keys()[to_state]])
		return false
	var old_state := current_state
	previous_state = old_state
	current_state = to_state
	state_changed.emit(old_state, current_state, data)
	_refresh_ui()
	return true


func resolve_event(next_state: State, data: Dictionary = {}) -> bool:
	if current_state != State.EVENT:
		push_warning("FSM: resolve_event solo puede usarse desde EVENT.")
		return false
	return request_state(next_state, data)


func force_state_for_debug(to_state: State) -> void:
	# Debug controls intentionally bypass normal transitions so every state can be tested.
	if to_state == current_state:
		return
	if to_state == State.EVENT:
		_event_data = _make_test_event()
	var old_state := current_state
	previous_state = old_state
	current_state = to_state
	state_changed.emit(old_state, current_state, {"debug": true, "event": _event_data})
	_refresh_ui()


func _on_debug_event_pressed() -> void:
	print("DEBUG: Forzar EVENT")
	force_state_for_debug(State.EVENT)
	_show_event_dialog()


func _on_debug_adrift_pressed() -> void:
	print("DEBUG: Forzar ADRIFT")
	force_state_for_debug(State.ADRIFT)


func _on_debug_sunk_pressed() -> void:
	print("DEBUG: Forzar SUNK")
	force_state_for_debug(State.SUNK)


func _show_event_dialog() -> void:
	if not event_dialog:
		push_warning("FSMController: no se encontró EventDialog.")
		return
	event_dialog.title = str(_event_data.get("title", "Evento de altamar"))
	event_dialog.dialog_text = str(_event_data.get("description", "Evento de prueba."))
	event_dialog.ok_button_text = "Continuar"
	event_dialog.popup_centered()


func _on_cta_pressed() -> void:
	match current_state:
		State.FIRST_TIME_GPS:
			request_state(State.PORT_IDLE, {"setup": "LOCAL_GPS_MOCK"})
		State.PORT_IDLE:
			if destination_dialog:
				destination_dialog.popup_centered()
			else:
				destination_requested.emit()
		State.PORT_TRAVEL:
			request_state(State.PAUSED_AT_SEA)
		State.PAUSED_AT_SEA:
			request_state(State.PORT_TRAVEL)
		State.EVENT:
			return
		State.ADRIFT:
			# Local-only mock. This does not implement or claim a real advertisement.
			dobloons_onboard += emergency_doubloons
			travel_elapsed = maxf(0.0, travel_elapsed - 5.0)
			request_state(State.PORT_TRAVEL, {"result": "MOCK_EMERGENCY_FUEL"})
		State.SUNK:
			hull_hp = 25
			dobloons_onboard = emergency_doubloons
			travel_elapsed = 0.0
			event_triggered_this_trip = false
			request_state(State.PORT_IDLE, {"result": "MOCK_RECOVERY"})
			recovery_requested.emit()


func _on_destination_confirmed() -> void:
	travel_elapsed = 0.0
	event_triggered_this_trip = false
	request_state(State.PORT_TRAVEL, {"destination": "DESTINATION_MOCK"})


func _on_event_acknowledged() -> void:
	# The placeholder event dialog resumes travel. Full options will use EventOverlay/EventDatabase.
	resolve_event(State.PORT_TRAVEL, {"result": "TEST_EVENT_ACKNOWLEDGED"})


func _make_test_event() -> Dictionary:
	return {
		"id": "TEST_EVENT_50_PERCENT",
		"title": "⚠ Evento de altamar",
		"description": "El Vigía informa de una situación inesperada. Este evento es una simulación local del Sprint 1.",
		"risk_level": "MEDIO"
	}


func _refresh_ui() -> void:
	if cta_button:
		var config: Dictionary = CTA.get(current_state, {"text": "⚓", "disabled": true})
		cta_button.text = str(config.text)
		cta_button.disabled = bool(config.disabled)
	if status_label:
		status_label.text = "Estado: " + State.keys()[current_state]
	if hull_label:
		hull_label.text = "Casco %d/100" % hull_hp
	if doubloons_label:
		doubloons_label.text = "🪙 %d" % dobloons_onboard
	if eta_label:
		if current_state == State.PORT_TRAVEL:
			eta_label.text = "ETA %ds" % maxi(0, int(ceil(simulated_travel_seconds - travel_elapsed)))
		elif current_state == State.PAUSED_AT_SEA:
			eta_label.text = "Viaje pausado"
		else:
			eta_label.text = "ETA —"
	if risk_label:
		risk_label.text = "Riesgo: " + ("ALTO" if current_state in [State.EVENT, State.ADRIFT, State.SUNK] else "BAJO")

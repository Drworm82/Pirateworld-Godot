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
var _log_sequence: int = 0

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
	_log("BOOT", "FSM inicializando", {"scene": str(get_tree().current_scene.scene_file_path) if get_tree().current_scene else "unknown"})
	_connect_button(cta_button, _on_cta_pressed, "CenterCTA")
	_connect_button(force_event_button, _on_debug_event_pressed, "BtnForceEvent")
	_connect_button(force_adrift_button, _on_debug_adrift_pressed, "BtnForceAdrift")
	_connect_button(force_sunk_button, _on_debug_sunk_pressed, "BtnForceSunk")
	if destination_dialog:
		if not destination_dialog.confirmed.is_connected(_on_destination_confirmed):
			destination_dialog.confirmed.connect(_on_destination_confirmed)
		_log("SIGNAL_CONNECTED", "DestinationDialog.confirmed conectado")
	else:
		_log("MISSING_NODE", "DestinationDialog no encontrado", {}, true)
	if event_dialog:
		if not event_dialog.confirmed.is_connected(_on_event_acknowledged):
			event_dialog.confirmed.connect(_on_event_acknowledged)
		_log("SIGNAL_CONNECTED", "EventDialog.confirmed conectado")
	else:
		_log("MISSING_NODE", "EventDialog no encontrado", {}, true)
	_refresh_ui()
	_log("READY", "FSM lista", _snapshot())


func _log(event_type: String, message: String, details: Dictionary = {}, is_error: bool = false) -> void:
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
	else:
		print(line)


func _state_name(state: State) -> String:
	return State.keys()[int(state)]


func _snapshot() -> Dictionary:
	return {
		"state": _state_name(current_state),
		"previous_state": _state_name(previous_state),
		"hull_hp": hull_hp,
		"doubloons": dobloons_onboard,
		"travel_elapsed": snappedf(travel_elapsed, 0.1),
		"travel_seconds": simulated_travel_seconds,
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


func _process(delta: float) -> void:
	if current_state != State.PORT_TRAVEL:
		return
	var previous_elapsed := travel_elapsed
	travel_elapsed += delta
	var expected_burn := int(floor(travel_elapsed / 5.0))
	var actual_burn := int(floor(previous_elapsed / 5.0))
	if expected_burn > actual_burn:
		var burn_amount := expected_burn - actual_burn
		dobloons_onboard = maxi(0, dobloons_onboard - burn_amount)
		_log("FUEL_BURN", "Se consumieron doblones durante el viaje", {"burned": burn_amount, "remaining": dobloons_onboard, "elapsed": snappedf(travel_elapsed, 0.1)})
		_refresh_ui()
	if dobloons_onboard <= 0:
		_log("AUTO_TRIGGER", "Combustible agotado; se fuerza ADRIFT", {"reason": "FUEL_EMPTY"}, true)
		request_state(State.ADRIFT, {"reason": "FUEL_EMPTY"})
		return
	if not event_triggered_this_trip and travel_elapsed >= simulated_travel_seconds * 0.5:
		event_triggered_this_trip = true
		_event_data = _make_test_event()
		_log("AUTO_TRIGGER", "Se alcanzó el 50% del viaje; evento activado", {"event": _event_data, "elapsed": snappedf(travel_elapsed, 0.1)})
		if request_state(State.EVENT, _event_data):
			_show_event_dialog()
		return
	if travel_elapsed >= simulated_travel_seconds:
		var completed_elapsed := snappedf(travel_elapsed, 0.1)
		travel_elapsed = 0.0
		event_triggered_this_trip = false
		_log("TRAVEL_COMPLETED", "Viaje completado; llegada a puerto", {"elapsed_seconds": completed_elapsed, "destination": "DESTINATION_MOCK"})
		request_state(State.PORT_IDLE, {"result": "DESTINATION_REACHED", "destination": "DESTINATION_MOCK"})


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
	_log("EVENT_RESOLVED", "Evento resuelto", {"next_state": _state_name(next_state), "data": data})
	return request_state(next_state, data)


func force_state_for_debug(to_state: State) -> void:
	_log("DEBUG_ACTION", "Se solicitó forzar estado", {"target": _state_name(to_state), "source": "debug_panel"})
	if to_state == current_state:
		_log("DEBUG_NOOP", "El estado ya era el solicitado; no hubo transición", {"target": _state_name(to_state)})
		return
	if to_state == State.EVENT:
		_event_data = _make_test_event()
	var old_state := current_state
	previous_state = old_state
	current_state = to_state
	var data := {"debug": true, "event": _event_data}
	_log("STATE_CHANGED", "Cambio de estado forzado por depuración", {"from": _state_name(old_state), "to": _state_name(current_state), "data": data})
	state_changed.emit(old_state, current_state, data)
	_refresh_ui()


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
	event_dialog.ok_button_text = "Continuar"
	event_dialog.popup_centered()
	_log("DIALOG_SHOWN", "EventDialog abierto", {"title": event_dialog.title, "visible": event_dialog.visible, "text": event_dialog.dialog_text})


func _on_cta_pressed() -> void:
	_log("BUTTON_PRESSED", "CTA central pulsado", {"state_before": _state_name(current_state), "button_text": cta_button.text if cta_button else "<missing>"})
	match current_state:
		State.FIRST_TIME_GPS:
			request_state(State.PORT_IDLE, {"setup": "LOCAL_GPS_MOCK"})
		State.PORT_IDLE:
			if destination_dialog:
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
			travel_elapsed = maxf(0.0, travel_elapsed - 5.0)
			_log("MOCK_RECOVERY", "Combustible de emergencia simulado; no se mostró anuncio real", {"added_doubloons": emergency_doubloons, "balance": dobloons_onboard})
			request_state(State.PORT_TRAVEL, {"result": "MOCK_EMERGENCY_FUEL"})
		State.SUNK:
			hull_hp = 25
			dobloons_onboard = emergency_doubloons
			travel_elapsed = 0.0
			event_triggered_this_trip = false
			_log("MOCK_RECOVERY", "Recuperación simulada del barco", {"hull_hp": hull_hp, "doubloons": dobloons_onboard})
			request_state(State.PORT_IDLE, {"result": "MOCK_RECOVERY"})
			recovery_requested.emit()
	_log("CTA_HANDLED", "CTA procesado", _snapshot())


func _on_destination_confirmed() -> void:
	_log("DIALOG_CONFIRMED", "DestinationDialog confirmado", {"destination": "DESTINATION_MOCK"})
	travel_elapsed = 0.0
	event_triggered_this_trip = false
	request_state(State.PORT_TRAVEL, {"destination": "DESTINATION_MOCK"})


func _on_event_acknowledged() -> void:
	_log("DIALOG_CONFIRMED", "EventDialog confirmado con Continuar")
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
		status_label.text = "Estado: " + _state_name(current_state)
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
	_log("UI_REFRESHED", "HUD actualizado", _snapshot())

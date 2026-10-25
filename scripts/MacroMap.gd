extends Node2D
## Lightweight macro-navigation map. Reads the FSM and JSON catalog; it does not own game state.

const SEA := Color("#0a3040")
const ISLAND := Color("#315f50")
const ISLAND_EDGE := Color("#78a58a")
const ROUTE_COLOR := Color("#f2d28b")
const ORIGIN_COLOR := Color("#8ee3b2")
const DESTINATION_COLOR := Color("#ffd166")
const SHIP_COLOR := Color("#fff3c4")

@onready var controller: Variant = get_node_or_null("../../FSMController")


func _process(_delta: float) -> void:
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not event is InputEventMouseButton:
		return
	var mouse_event := event as InputEventMouseButton
	if not mouse_event.pressed or mouse_event.button_index != MOUSE_BUTTON_LEFT:
		return
	if controller == null or int(controller.current_state) != 1:
		return

	var click_position := to_local(mouse_event.position)
	var destinations: Array = controller.destination_catalog
	for destination in destinations:
		if typeof(destination) != TYPE_DICTIONARY or not destination.has("x") or not destination.has("y"):
			continue
		var point := _position_of(destination)
		if click_position.distance_to(point) <= 20.0:
			controller.select_destination_from_map(str(destination.get("id", "")))
			get_viewport().set_input_as_handled()
			return


func _draw() -> void:
	if controller == null:
		return

	# Subtle geographic shapes keep the map readable without requiring external assets.
	draw_colored_polygon(PackedVector2Array([
		Vector2(40, 150), Vector2(125, 122), Vector2(194, 145),
		Vector2(215, 190), Vector2(172, 230), Vector2(90, 218)
	]), ISLAND)
	draw_colored_polygon(PackedVector2Array([
		Vector2(430, 285), Vector2(488, 255), Vector2(536, 278),
		Vector2(525, 320), Vector2(472, 335), Vector2(442, 315)
	]), ISLAND)
	draw_colored_polygon(PackedVector2Array([
		Vector2(760, 455), Vector2(824, 420), Vector2(885, 445),
		Vector2(902, 500), Vector2(852, 528), Vector2(786, 510)
	]), ISLAND)
	draw_colored_polygon(PackedVector2Array([
		Vector2(1030, 165), Vector2(1095, 145), Vector2(1145, 180),
		Vector2(1128, 220), Vector2(1060, 228), Vector2(1028, 200)
	]), ISLAND)
	draw_arc(Vector2(640, 360), 230.0, 0.2, 2.5, 64, Color("#245063"), 2.0, true)

	var destinations: Array = controller.destination_catalog
	var origin_id := str(controller.origin_id)
	var current_destination: Dictionary = controller.current_destination
	var selected_destination: Dictionary = current_destination
	if selected_destination.is_empty() and controller.has_method("_selected_destination"):
		selected_destination = controller.call("_selected_destination")

	var origin := _find_destination(destinations, origin_id)
	if not origin.is_empty() and not selected_destination.is_empty():
		var route_start := _position_of(origin)
		var route_end := _position_of(selected_destination)
		if route_start != route_end:
			_draw_dashed_route(route_start, route_end, ROUTE_COLOR, 3.0)
			# Keep the ship visible while travelling, paused, handling an event, or adrift.
			# State.ADRIFT is enum value 5; the marker remains at the saved route progress.
			if int(controller.current_state) in [2, 3, 4, 5]:
				var duration := maxf(0.001, float(controller.simulated_travel_seconds))
				var progress := clampf(float(controller.travel_elapsed) / duration, 0.0, 1.0)
				var ship_position := route_start.lerp(route_end, progress)
				draw_circle(ship_position, 10.0, Color("#071f2a"))
				draw_circle(ship_position, 7.0, SHIP_COLOR)
				draw_line(ship_position + Vector2(-8, 0), ship_position + Vector2(8, 0), Color("#071f2a"), 2.0)
				# Keep the ship marker compact; progress is shown in the navigation HUD to
				# avoid colliding with the origin/destination labels near route endpoints.

	for destination in destinations:
		if typeof(destination) != TYPE_DICTIONARY or not destination.has("x") or not destination.has("y"):
			continue
		var destination_id := str(destination.get("id", ""))
		var point := _position_of(destination)
		var is_origin := destination_id == origin_id
		var is_selected := destination_id == str(selected_destination.get("id", ""))
		var marker_color: Color = ORIGIN_COLOR if is_origin else DESTINATION_COLOR if is_selected else Color("#d5e6e9")
		draw_circle(point, 11.0 if is_origin or is_selected else 7.0, Color("#071f2a"))
		draw_circle(point, 7.0 if is_origin or is_selected else 4.0, marker_color)
		var label := str(destination.get("name", destination_id))
		if is_origin:
			label += " · ORIGEN"
		elif is_selected:
			label += " · DESTINO"
		draw_string(ThemeDB.fallback_font, point + Vector2(14, 5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#f2f6f7"))

	if int(controller.current_state) in [2, 3, 4] and not current_destination.is_empty():
		var duration_text := "%d s" % int(ceil(maxf(0.0, float(controller.simulated_travel_seconds) - float(controller.travel_elapsed))))
		var progress_text := "%d%%" % int(round(clampf(float(controller.travel_elapsed) / maxf(0.001, float(controller.simulated_travel_seconds)), 0.0, 1.0) * 100.0))
		draw_string(ThemeDB.fallback_font, Vector2(22, 130), "NAVEGACIÓN  ·  %s  ·  ETA %s  ·  %s" % [str(current_destination.get("name", "Destino")), duration_text, progress_text], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("#f2f6f7"))
	else:
		var selected_id := str(selected_destination.get("id", ""))
		if selected_id.is_empty() or selected_id == origin_id:
			draw_string(ThemeDB.fallback_font, Vector2(22, 130), "MAPA DE NAVEGACIÓN  ·  Haz clic en otro puerto para elegir destino", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("#f2f6f7"))
		else:
			var selected_name := str(selected_destination.get("name", selected_id))
			var selected_cost := int(selected_destination.get("cost", 0))
			var selected_duration := int(round(controller.call("_calculate_travel_duration", selected_destination)))
			draw_string(ThemeDB.fallback_font, Vector2(22, 130), "DESTINO: %s  ·  %ds  ·  COSTO %d doblones  ·  Pulsa ZARPAR para confirmar" % [selected_name, selected_duration, selected_cost], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("#f2f6f7"))


func _find_destination(destinations: Array, destination_id: String) -> Dictionary:
	for destination in destinations:
		if typeof(destination) == TYPE_DICTIONARY and str(destination.get("id", "")) == destination_id:
			return destination
	return {}


func _position_of(destination: Dictionary) -> Vector2:
	return Vector2(float(destination.get("x", 0.0)), float(destination.get("y", 0.0)))


func _draw_dashed_route(start: Vector2, finish: Vector2, color: Color, width: float) -> void:
	var distance := start.distance_to(finish)
	if distance <= 0.0:
		return
	var direction := (finish - start) / distance
	var segment_length := 12.0
	var gap_length := 8.0
	var offset := 0.0
	while offset < distance:
		var segment_end := minf(offset + segment_length, distance)
		draw_line(start + direction * offset, start + direction * segment_end, color, width, true)
		offset += segment_length + gap_length

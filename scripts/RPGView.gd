extends Node2D

const WORLD_SIZE := Vector2(1920.0, 1280.0)
const VIEW_RPG := 0
const VIEW_GPS := 1
const VIEW_ATLAS := 2
var current_view: int = VIEW_RPG
const TREE_POSITIONS: Array[Vector2] = [
	Vector2(420, 360), Vector2(480, 400), Vector2(540, 345),
	Vector2(720, 560), Vector2(780, 610), Vector2(840, 560),
	Vector2(1250, 320), Vector2(1310, 370), Vector2(1380, 330),
	Vector2(1170, 850), Vector2(1240, 900), Vector2(1320, 850),
	Vector2(520, 850), Vector2(590, 900), Vector2(660, 850)
]

@onready var player: CharacterBody2D = $Player
@onready var status_label: Label = $UI/TopBar/TopVBox/StatusLabel
@onready var primary_action: Button = $UI/BottomNav/BottomHBox/CenterCTA
@onready var debug_panel: Control = $UI/DebugPanel
@onready var view_selector: OptionButton = $UI/TopBar/TopVBox/HeaderHBox/ViewSelector


func _ready() -> void:
	_build_tree_collisions()
	player.global_position = Vector2(960.0, 640.0)
	status_label.text = "Vista RPG · Mover: WASD o flechas"
	primary_action.text = "VISTA RPG"
	primary_action.disabled = true
	debug_panel.visible = false
	view_selector.item_selected.connect(_on_view_selected)
	_apply_view_mode(0)
	queue_redraw()


func _draw() -> void:
	if current_view == VIEW_GPS:
		_draw_gps_map()
		return
	if current_view == VIEW_ATLAS:
		_draw_world_atlas()
		return

	draw_rect(Rect2(Vector2.ZERO, WORLD_SIZE), Color("#173f54"))

	var island := PackedVector2Array([
		Vector2(210, 390), Vector2(280, 260), Vector2(470, 190),
		Vector2(700, 155), Vector2(930, 190), Vector2(1110, 150),
		Vector2(1370, 210), Vector2(1590, 330), Vector2(1730, 500),
		Vector2(1690, 710), Vector2(1760, 870), Vector2(1610, 1040),
		Vector2(1380, 1110), Vector2(1130, 1080), Vector2(900, 1150),
		Vector2(660, 1100), Vector2(470, 1120), Vector2(300, 980),
		Vector2(190, 780), Vector2(150, 590)
	])
	draw_colored_polygon(island, Color("#d8c18a"))

	var inner_island := PackedVector2Array([
		Vector2(250, 410), Vector2(320, 300), Vector2(490, 235),
		Vector2(700, 205), Vector2(930, 235), Vector2(1110, 200),
		Vector2(1350, 250), Vector2(1550, 365), Vector2(1680, 510),
		Vector2(1645, 700), Vector2(1710, 860), Vector2(1580, 995),
		Vector2(1370, 1060), Vector2(1130, 1035), Vector2(900, 1100),
		Vector2(680, 1055), Vector2(485, 1070), Vector2(330, 950),
		Vector2(225, 765), Vector2(190, 590)
	])
	draw_colored_polygon(inner_island, Color("#5c9b65"))

	for point in [
		Vector2(360, 500), Vector2(650, 330), Vector2(940, 410),
		Vector2(1050, 720), Vector2(1450, 540), Vector2(1490, 800),
		Vector2(850, 950), Vector2(420, 760), Vector2(1120, 960)
	]:
		draw_circle(point, 20.0, Color("#70ad70"))
		draw_circle(point + Vector2(5, -4), 10.0, Color("#8bc47c"))

	# Temporary camp to mark the future player base.
	draw_rect(Rect2(Vector2(900, 690), Vector2(42, 32)), Color("#6b4934"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(890, 690), Vector2(921, 662), Vector2(952, 690)
	]), Color("#c86f4a"))
	draw_rect(Rect2(Vector2(910, 704), Vector2(10, 18)), Color("#2d3540"))

	for point in TREE_POSITIONS:
		draw_circle(point + Vector2(0, 5), 17.0, Color("#274d3e"))
		draw_circle(point, 15.0, Color("#2e6848"))
		draw_circle(point + Vector2(-4, -4), 8.0, Color("#49865a"))


func _build_tree_collisions() -> void:
	for index in TREE_POSITIONS.size():
		var tree_body := StaticBody2D.new()
		tree_body.name = "TreeObstacle%02d" % index
		tree_body.position = TREE_POSITIONS[index]
		tree_body.collision_layer = 1
		tree_body.collision_mask = 1

		var collision := CollisionShape2D.new()
		var shape := CircleShape2D.new()
		shape.radius = 12.0
		collision.shape = shape
		tree_body.add_child(collision)
		add_child(tree_body)


func _on_view_selected(index: int) -> void:
	_apply_view_mode(index)


func _draw_gps_map() -> void:
	# Simplified island-scale representation: full coastline and player marker.
	draw_rect(Rect2(Vector2.ZERO, WORLD_SIZE), Color("#0a3040"))
	var coastline := PackedVector2Array([
		Vector2(210, 390), Vector2(280, 260), Vector2(470, 190), Vector2(700, 155),
		Vector2(930, 190), Vector2(1110, 150), Vector2(1370, 210), Vector2(1590, 330),
		Vector2(1730, 500), Vector2(1690, 710), Vector2(1760, 870), Vector2(1610, 1040),
		Vector2(1380, 1110), Vector2(1130, 1080), Vector2(900, 1150), Vector2(660, 1100),
		Vector2(470, 1120), Vector2(300, 980), Vector2(190, 780), Vector2(150, 590)
	])
	draw_colored_polygon(coastline, Color("#d8c18a"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(250, 410), Vector2(320, 300), Vector2(490, 235), Vector2(700, 205),
		Vector2(930, 235), Vector2(1110, 200), Vector2(1350, 250), Vector2(1550, 365),
		Vector2(1680, 510), Vector2(1645, 700), Vector2(1710, 860), Vector2(1580, 995),
		Vector2(1370, 1060), Vector2(1130, 1035), Vector2(900, 1100), Vector2(680, 1055),
		Vector2(485, 1070), Vector2(330, 950), Vector2(225, 765), Vector2(190, 590)
	]), Color("#5c9b65"))
	for point in TREE_POSITIONS:
		draw_circle(point, 8.0, Color("#2e6848"))
	draw_circle(player.global_position, 13.0, Color("#f2d28b"))
	draw_circle(player.global_position, 6.0, Color("#e95d4f"))


func _draw_world_atlas() -> void:
	# World scale: the home island is a point, with surrounding explored land and fog.
	draw_rect(Rect2(Vector2.ZERO, WORLD_SIZE), Color("#071e2b"))
	for patch in [Rect2(110, 90, 360, 250), Rect2(620, 180, 300, 210), Rect2(1120, 80, 470, 260), Rect2(260, 790, 520, 300), Rect2(1040, 760, 430, 260)]:
		draw_rect(patch, Color("#102f3a"))
	for island_point in [Vector2(270, 210), Vector2(780, 290), Vector2(1350, 200), Vector2(520, 920), Vector2(1260, 880)]:
		draw_circle(island_point, 8.0, Color("#5c9b65"))
	# Current/home island marker; no detailed coastline at this scale.
	draw_circle(Vector2(960, 640), 11.0, Color("#f2d28b"))
	draw_circle(Vector2(960, 640), 5.0, Color("#e95d4f"))
	# Undiscovered regions remain obscured by fog of war.
	for fog in [Rect2(0, 0, 500, 150), Rect2(500, 0, 360, 110), Rect2(1450, 300, 470, 380), Rect2(0, 800, 240, 480), Rect2(800, 1050, 600, 230)]:
		draw_rect(fog, Color(0.015, 0.045, 0.07, 0.88))


func _apply_view_mode(index: int) -> void:
	current_view = clampi(index, VIEW_RPG, VIEW_ATLAS)
	queue_redraw()
	var camera := player.get_node_or_null("Camera2D") as Camera2D
	if camera == null:
		return
	match index:
		0:
			camera.zoom = Vector2(1.6, 1.6)
			camera.position = Vector2.ZERO
			status_label.text = "Vista RPG · Mover: WASD o flechas · Zoom: rueda"
			primary_action.text = "VISTA RPG"
			primary_action.disabled = true
			player.visible = true
		1:
			camera.zoom = Vector2(0.75, 0.75)
			camera.position = Vector2.ZERO
			status_label.text = "Vista GPS / Isla · Explora la isla · Zoom: rueda"
			primary_action.text = "VISTA GPS"
			primary_action.disabled = true
			player.visible = true
		2:
			camera.zoom = Vector2(0.75, 0.75)
			camera.position = Vector2.ZERO
			status_label.text = "Atlas / Mundo · Vista general · Zoom: rueda"
			primary_action.text = "VISTA MUNDO"
			primary_action.disabled = true
			player.visible = true

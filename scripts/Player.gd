class_name Player
extends CharacterBody2D

signal state_changed(old_state: State, new_state: State)

enum State { IDLE, RUN }

const ACTIONS := ["move_left", "move_right", "move_up", "move_down"]

@export var speed: float = 120.0
@export var map_limits: Rect2i = Rect2i(0, 0, 1280, 720)

@onready var camera: Camera2D = $Camera2D
@onready var sprite: Sprite2D = $Sprite2D

var current_state: State = State.IDLE


func _ready() -> void:
	for action in ACTIONS:
		if not InputMap.has_action(action):
			push_error("Player: falta la acción '%s' en InputMap" % action)
			set_physics_process(false)
			return

	_create_placeholder_texture()
	camera.enabled = true
	if map_limits.size != Vector2i.ZERO:
		camera.limit_left = map_limits.position.x
		camera.limit_top = map_limits.position.y
		camera.limit_right = map_limits.end.x
		camera.limit_bottom = map_limits.end.y


func _physics_process(_delta: float) -> void:
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = direction * speed

	if direction == Vector2.ZERO:
		_change_state(State.IDLE)
	else:
		_change_state(State.RUN)

	move_and_slide()


func _change_state(to_state: State) -> void:
	if to_state == current_state:
		return
	var old_state := current_state
	current_state = to_state
	state_changed.emit(old_state, to_state)


func _create_placeholder_texture() -> void:
	var image := Image.create(16, 20, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.0, 0.0, 0.0, 0.0))
	var outline := Color("#17324d")
	var body_color := Color("#42c6c8")
	var highlight := Color("#e9ffff")

	for y in range(20):
		for x in range(16):
			if x == 0 or x == 15 or y == 0 or y == 19:
				image.set_pixel(x, y, outline)
			else:
				image.set_pixel(x, y, body_color)

	image.set_pixel(4, 5, highlight)
	image.set_pixel(5, 5, highlight)
	image.set_pixel(10, 5, highlight)
	image.set_pixel(11, 5, highlight)
	sprite.texture = ImageTexture.create_from_image(image)

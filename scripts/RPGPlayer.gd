extends CharacterBody2D

@export var speed: float = 150.0
@export var movement_bounds := Rect2(Vector2(160.0, 140.0), Vector2(1600.0, 980.0))

@onready var camera: Camera2D = $Camera2D

const ACTION_KEYS := {
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"move_up": [KEY_W, KEY_UP],
	"move_down": [KEY_S, KEY_DOWN]
}


func _ready() -> void:
	_ensure_input_actions()
	camera.enabled = true
	# Close local framing inspired by classic top-down SNES/GBA RPGs.
	# At 2.4x, the viewport shows roughly 533x300 world units at 1280x720.
	camera.zoom = Vector2(2.4, 2.4)
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = 1920
	camera.limit_bottom = 1280


func _physics_process(_delta: float) -> void:
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = direction * speed
	move_and_slide()
	global_position.x = clampf(global_position.x, movement_bounds.position.x, movement_bounds.end.x)
	global_position.y = clampf(global_position.y, movement_bounds.position.y, movement_bounds.end.y)


func _draw() -> void:
	draw_circle(Vector2.ZERO, 8.0, Color("#102d3a"))
	draw_circle(Vector2.ZERO, 5.0, Color("#53e6d0"))
	draw_circle(Vector2(-1.5, -1.5), 1.5, Color("#eafffc"))


func _ensure_input_actions() -> void:
	for action in ACTION_KEYS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for keycode in ACTION_KEYS[action]:
			var already_bound := false
			for existing_event in InputMap.action_get_events(action):
				if existing_event is InputEventKey and existing_event.physical_keycode == keycode:
					already_bound = true
					break
			if not already_bound:
				var key_event := InputEventKey.new()
				key_event.physical_keycode = keycode
				InputMap.action_add_event(action, key_event)

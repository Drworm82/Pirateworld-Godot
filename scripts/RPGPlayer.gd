extends CharacterBody2D

@export var speed: float = 150.0
@export var movement_bounds := Rect2(Vector2(160.0, 140.0), Vector2(1600.0, 980.0))

@onready var camera: Camera2D = $Camera2D

const CHARACTER_SHEET_BASE64 := "iVBORw0KGgoAAAANSUhEUgAAAEAAAABgCAYAAACtxXToAAAAAXNSR0IArs4c6QAABUBJREFUeJztXDFo3EgUfevEjQm2rzW75WEMy0EwJuCrFu6ucuCqlCnjzsWZdNsE0oWkT5vS1xzYuLgzHFdkmysMwcGFq7BimxT2HsFNYvaKzSij0Z/RH81oxkL6YNBK+u/NH0szo/el30FFttbtz+Tfk+SsUxWXC7+2US4BrHX7s6fbK5l9L0ZTa4wQ/CSoSwCUrw+MqvhzgC4BrHX7s53eIgBgo7eUOXY+vgYAHI0/F2KE5M+AuQQg+xYZByMU/10dgCBUbae3iCP0Z6b/xP7uFrn/5et/tY2KxX+XOK9UAJPkrHOE/uzv59sAgMFwBHV7o7fEupdD8i9kAMafU/LBcJSCi+2N3lLhPSxMkKvbxgAi8C/oDtgGAMyDkBsu2/Hxe6upMBR/pgN8BKDDcPGtkl+7DlB7fTAcsefhX9+QQwv+ePwlbWQRRhl+sXgy8RvXARwAUwDC//7DO6Z24vTwRjuVleVf6/ZnHF7VP93gAMhAaiPq6q8dBJti3jpgkpx1xCWWTJdzx5PpMk4Pb7SXvy/+08MbLT+Qv3oWVABTABSAaq8ePEjPl/9kHlMALvzyfopftE223BVgCoACUBswGI7Q7exh9Woz89ft7Bl9ffAL0/FTM0lmuJ0HgNn3P/xEAg+GJ6zL99PlW9Y+1WLwG8eAi3cnuHh3UsRXa/92FojdgNimFUSAuXAAzJ/B5X2mlWDd/Ok1Z0kTz+Tyb1XcDG1Um+Tj2vW4fDK1z8Zs/F35bdtamVbf5gXavEDebmNeIDcN6gCebq/k/iuUr06aPh9fY6e3yMIIyZ+ZBTgARZK0OLeMxeAnp8GyAQC0pG2Ss2Pz5zrARwBAVpeXpe4yOYEq+bVLYVlZ3d/dwv7uFkuTPz5+D4AvZcfmz3WASwCT5KzzYjRNMWTjqsqh+XN5AdcABIaLb0h+Vl6ASy58KVmb0uRNGKH4yWcBlwB08jRXDA3NT06DH36P+gAXlL/xgkiQDqBk7tvCR94CyXQZ3ZX/FMBLNqiQrx/9ec728cn/zQc4+GUDADA4pLPOWkXIJYjf/voZny7fYhWbAIB73/2Ij3hmheHC3+3spTL4k4M5P2DRAatXm3hy8HX7axAfwZenVQ2ekxOIxd8OgqaDLkmJuvg3/gqgBZHLfwAAFwDWpe0iq6O/17wAZSI5EUIVVnMAHCvMC4jfNg8jsr9NY3zw6/CsZXFXa/MCbV4gb43JC5je9A6RF7DhJ6fB8/F17n19AcDR5YFy0nYMfu006KLNC6Mk7iPNu8Cx+I3rANsA1Hf2hckavY2F4M+9JeYzAGHCl1J7Y/OzngW4AQD619VtvxcIxZ/rAB8BUBguvlXyGxdCTcgNaBdCTckNaGeBpuQGGi+IVNYBoXMBRaZrj/YWCKnNV8HPldWNK8Fkupw23laft9Hmq+Dn5ia0HbB6NXeU9fnQuYEQ/O0gWHRCHbR9F//GXwHaMWCd0NbXLQSJuvhXkhcoo89XaSI3ATC+FxAm6+khvxfwxc/NJ7R5AVcAnW+bFyDsNuYFyNxgW0eoRABtHSFHi8Xf+JWg1wIK8oJDZ9w6QKH4tWMAF0A1qgIMwJO1Y/CTg0nZAEwYNmV4QvKzvhcwAah+gF0dH5/8wtemDE/uFgDC1vHxxS/729QxSoHqWgfI1b+dBn0BTZJydXx888tcKj9Vx8hrHSF5v20ZHB/8Mge3jpHXOkLCbOr4+OQXaXGbOkZtHSETUB3qALn6t7NA7AbENuPDUB3qALn6V/69gJojqFIdpriKXq8t/F5At09nVeQQqsxL/A/MPg9/RKQLSAAAAABJRU5ErkJggg=="
const FRAME_SIZE := Vector2i(16, 24)
const MIN_CAMERA_ZOOM := 0.25
const MAX_CAMERA_ZOOM := 3.2
const CAMERA_ZOOM_STEP := 0.2
const ACTION_KEYS := {
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"move_up": [KEY_W, KEY_UP],
	"move_down": [KEY_S, KEY_DOWN]
}
const DIRECTION_ROWS := {"down": 0, "left": 1, "right": 2, "up": 3}

var animated_sprite: AnimatedSprite2D


func _ready() -> void:
	_ensure_input_actions()
	camera.enabled = true
	# Close local framing inspired by classic top-down SNES/GBA RPGs.
	camera.zoom = Vector2(1.6, 1.6)
	# Shift the camera target slightly down so the player sits above the visual center beneath the shared top bar.
	camera.offset = Vector2(0.0, 28.0)
	set_process_input(true)
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = 1920
	camera.limit_bottom = 1280
	_create_character_animations()


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton:
		return
	var mouse_event := event as InputEventMouseButton
	if not mouse_event.pressed:
		return
	if mouse_event.button_index == MOUSE_BUTTON_WHEEL_UP:
		_set_camera_zoom(camera.zoom.x + CAMERA_ZOOM_STEP)
		get_viewport().set_input_as_handled()
	elif mouse_event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_set_camera_zoom(camera.zoom.x - CAMERA_ZOOM_STEP)
		get_viewport().set_input_as_handled()


func _set_camera_zoom(value: float) -> void:
	var zoom_value := clampf(value, MIN_CAMERA_ZOOM, MAX_CAMERA_ZOOM)
	camera.zoom = Vector2(zoom_value, zoom_value)


func _physics_process(_delta: float) -> void:
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = direction * speed
	move_and_slide()
	global_position.x = clampf(global_position.x, movement_bounds.position.x, movement_bounds.end.x)
	global_position.y = clampf(global_position.y, movement_bounds.position.y, movement_bounds.end.y)

	if animated_sprite == null:
		return
	if direction == Vector2.ZERO:
		animated_sprite.stop()
		return

	var facing: String
	if absf(direction.x) > absf(direction.y):
		facing = "right" if direction.x > 0.0 else "left"
	else:
		facing = "down" if direction.y > 0.0 else "up"
	animated_sprite.play("walk_" + facing)


func _create_character_animations() -> void:
	var image := Image.new()
	var png_bytes := Marshalls.base64_to_raw(CHARACTER_SHEET_BASE64)
	var error := image.load_png_from_buffer(png_bytes)
	if error != OK:
		push_error("RPGPlayer: no se pudo cargar la spritesheet LPC/GB16")
		return

	var texture := ImageTexture.create_from_image(image)
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for direction in DIRECTION_ROWS:
		var animation_name: String = "walk_" + str(direction)
		frames.add_animation(animation_name)
		frames.set_animation_speed(animation_name, 8.0)
		frames.set_animation_loop(animation_name, true)
		var row: int = DIRECTION_ROWS[direction]
		for column in range(4):
			var atlas := AtlasTexture.new()
			atlas.atlas = texture
			atlas.region = Rect2i(column * FRAME_SIZE.x, row * FRAME_SIZE.y, FRAME_SIZE.x, FRAME_SIZE.y)
			frames.add_frame(animation_name, atlas)
	animated_sprite = AnimatedSprite2D.new()
	animated_sprite.name = "AnimatedSprite2D"
	animated_sprite.sprite_frames = frames
	animated_sprite.animation = "walk_down"
	animated_sprite.stop()
	add_child(animated_sprite)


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

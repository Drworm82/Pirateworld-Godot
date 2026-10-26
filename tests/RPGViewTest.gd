extends SceneTree

var _failures := 0


func _initialize() -> void:
	call_deferred("_run_test")


func _run_test() -> void:
	var packed_scene := load("res://RPGView.tscn") as PackedScene
	_expect(packed_scene != null, "RPGView.tscn carga como PackedScene")
	if packed_scene == null:
		quit(1)
		return

	var view := packed_scene.instantiate() as Node2D
	root.add_child(view)
	await process_frame

	var player := view.get_node_or_null("Player") as CharacterBody2D
	_expect(player != null, "la vista incluye un personaje CharacterBody2D")
	if player != null:
		_expect(player.get_node_or_null("CollisionShape2D") is CollisionShape2D, "el personaje tiene colisión")
		_expect(player.get_node_or_null("Camera2D") is Camera2D, "el personaje tiene cámara")
		var camera := player.get_node_or_null("Camera2D") as Camera2D
		_expect(camera.zoom.x >= 1.5 and camera.zoom.y >= 1.5 and camera.zoom.x <= 1.8 and camera.zoom.y <= 1.8, "la cámara muestra más terreno sin perder el encuadre local")
		_expect(camera.offset.y == 28.0, "la cámara compensa la barra superior del HUD")
		_expect(camera.zoom.x >= 1.2 and camera.zoom.x <= 3.2, "el zoom inicial está dentro de los límites permitidos")
		_expect(player.has_method("_set_camera_zoom"), "el personaje expone el control de zoom de cámara")
		var animated_sprite := player.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
		_expect(animated_sprite != null, "el personaje usa un sprite animado real")
		if animated_sprite != null and animated_sprite.sprite_frames != null:
			_expect(animated_sprite.sprite_frames.has_animation("walk_down"), "hay animación para caminar hacia abajo")
			_expect(animated_sprite.sprite_frames.has_animation("walk_up"), "hay animación para caminar hacia arriba")
			_expect(animated_sprite.sprite_frames.has_animation("walk_left"), "hay animación para caminar a la izquierda")
			_expect(animated_sprite.sprite_frames.has_animation("walk_right"), "hay animación para caminar a la derecha")
		_expect(player.global_position == Vector2(960.0, 640.0), "el personaje aparece en el centro de la isla")

	var obstacles := 0
	for child in view.get_children():
		if child is StaticBody2D and child.name.begins_with("TreeObstacle"):
			obstacles += 1
	_expect(obstacles >= 10, "la isla crea obstáculos sólidos para los árboles")
	_expect(view.get_node_or_null("UI/TopBar/TopVBox/HeaderHBox/TitleLabel") is Label, "la vista reutiliza el HUD compartido de AutoNav")
	var view_selector := view.get_node_or_null("UI/TopBar/TopVBox/HeaderHBox/ViewSelector") as OptionButton
	_expect(view_selector != null, "el HUD incluye selector de vistas")
	if view_selector != null:
		_expect(view_selector.item_count == 3, "el selector ofrece RPG, GPS/isla y Atlas/mundo")
		view_selector.select(1)
		view_selector.item_selected.emit(1)
		_expect(is_equal_approx((player.get_node("Camera2D") as Camera2D).zoom.x, 0.55), "GPS muestra la escala de isla completa")
		view_selector.select(2)
		view_selector.item_selected.emit(2)
		_expect(is_equal_approx((player.get_node("Camera2D") as Camera2D).zoom.x, 0.35) and view.get("current_view") == 2, "Atlas utiliza una representación macro y zoom global")
		view_selector.select(0)
		view_selector.item_selected.emit(0)
		_expect(is_equal_approx((player.get_node("Camera2D") as Camera2D).zoom.x, 1.6), "RPG recupera su escala de zoom y su vista local")
	_expect(view.get_node_or_null("UI/TopBar/TopVBox/StatusLabel") is Label, "el HUD muestra controles contextuales de la vista RPG")
	_expect((view.get_node("UI/TopBar/TopVBox/StatusLabel") as Label).text.contains("WASD"), "el HUD indica cómo mover al personaje")
	_expect(view.get_node_or_null("UI/BottomNav/BottomHBox/InventoryButton") is Button, "el HUD conserva la navegación inferior de AutoNav")
	_expect(view.get_node_or_null("UI/DestinationDialog") is ConfirmationDialog, "el HUD compartido conserva los diálogos de navegación")
	_expect(not (view.get_node("UI/DebugPanel") as Control).visible, "el panel de depuración de AutoNav no aparece en RPG")

	print("RESULTADO: %s (%d fallos)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _expect(condition: bool, message: String) -> void:
	if condition:
		print("OK: ", message)
	else:
		_failures += 1
		push_error("FALLO: " + message)

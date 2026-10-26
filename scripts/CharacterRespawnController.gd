class_name CharacterRespawnController
extends Node

const PLAYER_SCENE: PackedScene = preload("res://Player.tscn")
const DEFAULT_RESPAWN_POSITION := Vector2(640.0, 360.0)

@onready var world: Node2D = get_node_or_null("../World") as Node2D

var player: CharacterBody2D


func ensure_player_spawned() -> bool:
	if is_instance_valid(player):
		return true
	return respawn_player(DEFAULT_RESPAWN_POSITION)


func respawn_player(spawn_position: Vector2 = DEFAULT_RESPAWN_POSITION) -> bool:
	if world == null:
		push_error("CharacterRespawnController: no se encontró World")
		return false

	if not is_instance_valid(player):
		var instance := PLAYER_SCENE.instantiate() as CharacterBody2D
		if instance == null:
			push_error("CharacterRespawnController: Player.tscn no instancia un CharacterBody2D")
			return false
		world.add_child(instance)
		player = instance

	player.position = spawn_position
	player.velocity = Vector2.ZERO
	print("[PWLOG] CHARACTER_RESPAWNED position=(%s, %s)" % [spawn_position.x, spawn_position.y])
	return true

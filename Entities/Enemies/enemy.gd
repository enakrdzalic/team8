class_name Enemy
extends CharacterBody2D

const ZoneCamera = preload("res://Maps/zone_camera.gd")

signal butchered

@export var health: float = 5.0

var is_dead := false
var damage_after_death := 0.0
var home_zone := -1
var pursuit_zone := -1
var quality :int = 1
var freshness :float = 1

var patrol_points: Array[Vector2] = []
var current_patrol_index: int = 0

@onready var zone_camera := get_node_or_null("../ZoneCamera") as ZoneCamera
@onready var state_machine := $StateMachine
@onready var label := $Label

# Rough footprint used when testing how much of the body sits in the lamp beam.
const BEAM_HALF_EXTENTS := Vector2(22, 20)


func _ready() -> void:
	# quality = randi_range(min_quality, max_quality)
	if label != null:
		label.visible = false
	if zone_camera != null:
		home_zone = zone_camera.zone_containing(global_position)


func can_target_player(player: Node2D) -> bool:
	return is_player_in_zone(player, home_zone)

func can_pursue_player(player: Node2D) -> bool:
	var target_zone := pursuit_zone if pursuit_zone != -1 else home_zone
	return is_player_in_zone(player, target_zone)

func is_player_in_zone(player: Node2D, zone: int) -> bool:
	if not is_instance_valid(player):
		return false
	if zone == -1 or not is_instance_valid(zone_camera):
		return true
	return zone_camera.zone_containing(player.global_position, zone_camera.current_zone) == zone

func has_player_left_home_zone(player: Node2D) -> bool:
	if not is_instance_valid(player) or not is_instance_valid(zone_camera):
		return false
	if home_zone == -1:
		return false
	return not can_target_player(player)

func mark_dead() -> void:
	if is_dead:
		return
	is_dead = true
	pursuit_zone = -1
	velocity = Vector2.ZERO
	GameManager.record_kill()
	_queue_player_butcher_hint()

func can_be_dragged() -> bool:
	return is_dead or state_machine.current_state is EnemySleep

func sleep_hint() -> bool:
	return state_machine.current_state is EnemySleep

func get_zone_away_from_home() -> int:
	if home_zone == -1 or not is_instance_valid(zone_camera):
		return -1
	var zone := zone_camera.zone_containing(global_position)
	if zone == home_zone:
		return -1
	return zone

func _physics_process(_delta: float) -> void:
	if is_dead:
		return

	if velocity.length() > 0:
		$AnimatedSprite2D.play("enemy_walk")

	if velocity.x > 0:
		$AnimatedSprite2D.flip_h = false
	elif velocity.x < 0:
		$AnimatedSprite2D.flip_h = true
		
	move_and_slide()


func take_damage(damage: float, player: Node2D) -> void:
	var state = state_machine.current_state
	if is_dead:
		if state is EnemyDie and damage > 0 and damage_after_death < state.butchering_hit_count:
			damage_after_death += damage
			$HitFlashAnime.play("hit")
			if damage_after_death >= state.butchering_hit_count:
				var batch := MeatData.new()
				batch.quality = quality
				batch.freshness = clampf(freshness, 0.0, 1.0)
				var meat_pos := global_position
				if GameManager.meat_batches.size() >= player.max_meat_count:
					print("Meat limit reached, dropping meat on the ground.")
					if player.has_method("queue_inventory_full_hint"):
						player.queue_inventory_full_hint()
				else:
					print("Gathered meat: quality %d, freshness %.2f" % [batch.quality, batch.freshness])
					GameManager.gather_meat(batch, meat_pos)
					butchered.emit()
					print("butchered!")
					if GameManager.meat_batches.size() >= player.max_meat_count \
							and player.has_method("queue_inventory_full_hint"):
						player.queue_inventory_full_hint()
					queue_free()
		return

	if health > 0:
		health -= damage
		print("Enemy health: " + str(health))
		$HitFlashAnime.play("hit")

	if damage > 0 and (state is EnemySleep or state is EnemyPatrol):
		if health <= 0:
			state.Transitioned.emit(state, "EnemyDie")
		else:
			pursuit_zone = get_zone_away_from_home()
			state.Transitioned.emit(state, "EnemyChase")

func try_sleep_from_dart() -> void:
	var state = state_machine.current_state
	if health > 0 and state is EnemyPatrol:
		state.Transitioned.emit(state, "EnemySleep")
		_queue_player_butcher_hint()


func _queue_player_butcher_hint() -> void:
	var player := get_tree().get_first_node_in_group(&"Player")
	if player != null and player.has_method("queue_butcher_hint"):
		player.queue_butcher_hint()


func set_patrol_route(points: Array[Vector2]) -> void:
	patrol_points = points
	current_patrol_index = 0

func get_patrol_target() -> Vector2:
	return patrol_points[current_patrol_index]

func advance_patrol_target() -> void:
	if patrol_points.is_empty():
		return
		
	current_patrol_index = (
		current_patrol_index + 1
	) % patrol_points.size()

func needs_butcher() -> bool:
	var player = get_tree().get_first_node_in_group("Player") as CharacterBody2D
	if not is_dead:
		return false
	if GameManager.meat_batches.size() >= player.max_meat_count:
		return false
	var state = state_machine.current_state
	return state is EnemyDie and damage_after_death < state.butchering_hit_count

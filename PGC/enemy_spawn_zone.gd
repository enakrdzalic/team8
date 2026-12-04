class_name EnemySpawnZone
extends Node

@export_category("Enemy Spawn Settings")
@export var min_enemies: int = 1
@export var max_enemies: int = 3

@export_category("Enemy Quality Settings")
@export var min_quality : int = 3
@export var max_quality : int = 7

@export var enemy_scene: PackedScene

func generate(rng: RandomNumberGenerator, enemy_container: Node2D) -> void:

	if enemy_scene == null:
		return

	var routes: Array[PatrolRoute] = []

	for child in get_children():
		if child is PatrolRoute:
			if child.get_patrol_points().size() >= 2:
				routes.append(child)

	var enemy_count = rng.randi_range(
		min_enemies, max_enemies
	)

	enemy_count = mini(enemy_count, routes.size())

	var enemy_quality = rng.randi_range(min_quality, max_quality)

	for i in range(enemy_count):

		# Randomly select an available route
		var route_index = rng.randi_range(
			0, routes.size() - 1
		)

		var route = routes.pop_at(route_index)
		var points = route.get_patrol_points()
		var enemy = enemy_scene.instantiate() as Enemy
		enemy.set_patrol_route(points)
		enemy.position = enemy_container.to_local(points[0])
		enemy.quality = enemy_quality

		enemy_container.add_child(enemy)

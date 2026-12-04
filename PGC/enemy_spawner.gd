extends Node

@export var enemy_container: Node2D

var rng = RandomNumberGenerator.new()

func _ready() -> void:
    rng.randomize()
    generate_enemies.call_deferred()

func generate_enemies() -> void:
    for zone in get_children():
        if zone is EnemySpawnZone:
            zone.generate(rng, enemy_container)

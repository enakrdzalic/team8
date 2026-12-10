extends State
class_name EnemyDie

@export var enemy : CharacterBody2D
@export var rot_time : int = 10
@export var butchering_hit_count : int = 3

var freshness_elapsed: float = 0.0
var butchered: bool = false
var player: CharacterBody2D

func enter() -> void:
	print("dead")

	enemy.quality = enemy.quality / 2
	enemy.freshness = enemy.freshness - 0.1

	enemy.mark_dead()
	var sprite := enemy.get_node("AnimatedSprite2D") as AnimatedSprite2D
	sprite.play(&"enemy_die")
	enemy.get_node("Monster_Dying").post_event()
	var music = get_tree().current_scene.get_node("Combat_Music")
	
	if enemy.get_meta("in_combat", false):
		enemy.set_meta("in_combat", false)
		var count = music.get_meta("fighters", 0) - 1
		music.set_meta("fighters", max(count, 0))
		if count <= 0:
			Wwise.post_event("Stop_Combat_Music", music)
	
func physicsUpdate(delta: float) -> void:
	if butchered == false:
		freshness_elapsed += delta
		if freshness_elapsed >= rot_time:
			freshness_elapsed -= rot_time
			enemy.freshness = enemy.freshness - 0.1

func _on_sample_enemy_butchered() -> void:
	butchered = true

extends Area2D

@onready var meat_label: Label = $Label

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_update_label()


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group(&"Player"):
		GameManager.set_player_at_home(true)
		var before := GameManager.stored_meat.size() 
		GameManager.deposit_meat()
		_update_label()
		if GameManager.stored_meat.size() > before:          
			$MeatDrop.post_event()
		
	elif body.is_in_group(&"Enemy"):
		var enemy_state = body.state_machine.current_state
		if enemy_state is EnemySleep:
			var batch := MeatData.new()
			batch.quality = body.quality
			batch.freshness = clampf(body.freshness, 0.0, 1.0)
			var meat_pos := body.global_position
			GameManager.gather_meat(batch, meat_pos)
			GameManager.deposit_meat()
			_update_label()
			$MeatDrop.post_event() 
			body.queue_free()


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group(&"Player"):
		GameManager.set_player_at_home(false)


func _update_label() -> void:
	meat_label.text = "Meat: %d" % GameManager.stored_meat.size()

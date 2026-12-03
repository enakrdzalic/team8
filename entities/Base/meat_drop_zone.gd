extends Area2D

@onready var meat_label: Label = $Label



func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_update_label()


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group(&"Player"):
		GameManager.deposit_meat()
		_update_label()
	elif body.is_in_group(&"Enemy"):
		var enemy_state = body.state_machine.current_state
		if enemy_state is EnemySleep:
			var batch := MeatData.new()
			batch.quality = body.quality
			batch.freshness = clampf(body.freshness, 0.0, 1.0)
			GameManager.meat_batches.append(batch)
			GameManager.deposit_meat()
			_update_label()
			body.queue_free()



func _update_label() -> void:
	meat_label.text = "Meat: %d" % GameManager.stored_meat.size()



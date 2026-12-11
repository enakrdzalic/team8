extends Area2D

## How close a haulable body must be to the shop to count as storable.
const STORE_VICINITY := 180.0

@onready var meat_label: Label = $Label

func _ready() -> void:
	add_to_group(&"MeatDropZone")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	GameManager.storage_changed.connect(_on_storage_changed)
	_update_label()


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group(&"Player"):
		GameManager.set_player_at_home(true)


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group(&"Player"):
		GameManager.set_player_at_home(false)


func _on_storage_changed(_meat: int, _monsters: int) -> void:
	_update_label()


func _update_label() -> void:
	meat_label.text = "Stored %d" % GameManager.stored_meat.size()


func has_storable_sleepers() -> bool:
	return not _bodies_in_vicinity().is_empty()


## Bank any sleeping/dead monsters near the shop (conscious store — drag not required).
func store_overlapping_sleepers() -> void:
	for body in _bodies_in_vicinity():
		_store_body(body)


func _bodies_in_vicinity() -> Array[Node2D]:
	var found: Array[Node2D] = []
	for node in get_tree().get_nodes_in_group(&"Enemy"):
		if not is_instance_valid(node):
			continue
		if not _is_storable_body(node):
			continue
		if global_position.distance_to(node.global_position) <= STORE_VICINITY:
			found.append(node)
	return found


func _is_storable_body(body: Node2D) -> bool:
	if not is_instance_valid(body) or not body.is_in_group(&"Enemy"):
		return false
	if body.has_method("can_be_dragged"):
		return body.can_be_dragged()
	return false


func _store_body(body: Node2D) -> void:
	if not _is_storable_body(body):
		return
	# If the player is still hauling this one, clear the drag first.
	var player := get_tree().get_first_node_in_group(&"Player")
	if is_instance_valid(player) and player.get("dragged_body") == body:
		player.is_dragging = false
		if player.has_method("release"):
			player.release()
	var batch := MeatData.new()
	batch.quality = body.quality
	batch.freshness = clampf(body.freshness, 0.0, 1.0)
	GameManager.store_dragged_monster(batch)
	body.queue_free()

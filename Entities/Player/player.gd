extends CharacterBody2D

const ZoneCamera = preload("res://Maps/zone_camera.gd")
const DEATH_SCENE := "res://UI/death_page.tscn"

const HINT_SEE := "A monster! Press [J] to slay monsters with your cleaver, or press [K] to shoot ranged sleep darts to collect fresher, more expensive meat."

const HINT_BUTCHER := "Press [J] 3 times to butcher the monster and collect its meat. Or, press [Shift] to drag it back to the shop and collect even more meat."

const HINT_END_NIGHT := "A thoughtful retreat is a wise strategy. End your night to upgrade your equipment, enabling yourself to venture even farther into the darkness the next night."

const HINT_FIRST_HIT := "These monsters are strong. You should try to dodge their attacks if you want to survive."

const HINT_INVENTORY_FULL := "Your inventory is full. You should go back to the butcher shop to deposit the meat."

const BEAM_COVERAGE_NEEDED := 0.5

signal dart_count_changed(count: int)
signal health_changed(health: int)

@export var SPEED = 300.0
@export var weapon_damage: float = 1.0
@export var health: int = 5
@export var move_factor: float = 2
@export var camera_zoom_factor: float = 2

@export_category("Resource")
@export var HudScene: PackedScene
@export var Dart: PackedScene
@export var max_meat_count : int = 3
@export var max_dart_count : int = 3

var last_direction := Vector2.DOWN
var is_attacking: bool = false
var is_dragging: bool = false
var is_shooting: bool = false
var hitbox_offset : Vector2
var dragged_body: Node2D = null
var dragged_body_parent: Node = null
var drag_axis := Vector2.ZERO
var drag_sound_playing := false
var dart_count: int
var hit_wall_this_swing := false
var _pending_hint := ""

@onready var zone_camera := get_node_or_null("../ZoneCamera") as ZoneCamera
@onready var zone_camera_zoom = zone_camera.zoom

var flashlight: PointLight2D


func _ready() -> void:
	health += GameManager.upgrade_level(GameManager.Upgrade.HEALTH)
	weapon_damage += GameManager.upgrade_level(GameManager.Upgrade.DAMAGE) * GameManager.DAMAGE_PER_UPGRADE
	max_dart_count += GameManager.upgrade_level(GameManager.Upgrade.DART)
	dart_count = max_dart_count
	hitbox_offset = $AttackHitbox.position
	$AnimatedSprite2D.frame_changed.connect(_on_frame_changed)
	flashlight = get_node_or_null("Flashlight") as PointLight2D

func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed("attack") and not is_attacking:
		attack()

	if is_instance_valid(dragged_body) and not dragged_body.can_be_dragged():
		is_dragging = false
		release()

	if Input.is_action_pressed("drag") and not is_attacking:
		drag()
	else:
		is_dragging = false
		release()
	
	if Input.is_action_just_pressed("shoot") and not is_attacking and not is_dragging:

		if dart_count > 0:
			shoot()
			dart_count -= 1
			dart_count_changed.emit(dart_count)
		else:
			print("out of the dart!!")
		
	if is_attacking or is_shooting:
		velocity = Vector2.ZERO
		return

	process_movement()
	process_animation()
	move_and_slide()

## Handling Movement ##

func process_movement() -> void:
	var direction := Input.get_vector("left", "right", "up", "down")
	if is_instance_valid(dragged_body):
		direction = (direction * drag_axis).normalized()
	
	if direction != Vector2.ZERO:
		last_direction = direction
		# Only the actual haul is slow — holding Shift alone shouldn't encumber you.
		if is_instance_valid(dragged_body):
			velocity = direction * (SPEED / move_factor)
		else:
			velocity = direction * SPEED
		update_hitbox_offset()
	else:
		velocity = Vector2.ZERO
	var moving_body := is_instance_valid(dragged_body) and velocity != Vector2.ZERO
	if moving_body and not drag_sound_playing:
		dragged_body.get_node("Monster_Dragging").post_event()
		drag_sound_playing = true
	elif not moving_body and drag_sound_playing:
		stop_drag_sound()


func _drag_face_dir() -> Vector2:
	# Look at the body you're hauling so the walk reads as backwards.
	# Snap to a cardinal axis — a diagonal grab offset was yawing the lamp sideways.
	if is_instance_valid(dragged_body):
		var to_body := dragged_body.position
		if to_body.length_squared() > 0.0001:
			if absf(to_body.x) >= absf(to_body.y):
				return Vector2(signf(to_body.x), 0.0)
			return Vector2(0.0, signf(to_body.y))
	return last_direction


func get_look_direction() -> Vector2:
	if is_instance_valid(dragged_body):
		return _drag_face_dir()
	return last_direction


func has_storable_drag_loot() -> bool:
	return (
		is_instance_valid(dragged_body)
		and dragged_body.has_method("can_be_dragged")
		and dragged_body.can_be_dragged()
	)


## Bank a hauled sleeper/corpse at the butcher shop. Caller should only use this at home.
func store_drag_loot_at_home() -> bool:
	if not has_storable_drag_loot():
		return false
	var body := dragged_body
	var batch := MeatData.new()
	batch.quality = body.quality
	batch.freshness = clampf(body.freshness, 0.0, 1.0)
	is_dragging = false
	release()
	GameManager.store_dragged_monster(batch)
	body.queue_free()
	return true


func process_animation() -> void:
	if is_attacking:
		return
	var face := get_look_direction()
	if velocity != Vector2.ZERO:
		play_animation("run", face)
	else:
		play_animation("idle", face)
	
func play_animation(prefix: String, dir: Vector2) -> void:
	# Use the dominant axis so tiny diagonal input doesn't flip left/right vs up/down
	# every frame (that restarts the anim and looks like flickering).
	var anim := prefix
	if absf(dir.x) > absf(dir.y):
		anim += "_right" if dir.x > 0.0 else "_left"
	elif absf(dir.y) > 0.0:
		anim += "_down" if dir.y > 0.0 else "_up"
	else:
		$AnimatedSprite2D.stop()
		return
	if $AnimatedSprite2D.animation != anim or not $AnimatedSprite2D.is_playing():
		$AnimatedSprite2D.play(anim)

## Handling Attacking ##

func attack() -> void:
	$HeavyAttack.post_event()
	hit_wall_this_swing = false
	is_attacking = true
	$AttackHitbox/CollisionShape2D.set_deferred("disabled", false)
	play_animation("attack", last_direction)

func _on_animated_sprite_2d_animation_finished() -> void:
	if is_attacking:
		is_attacking = false
		$AttackHitbox/CollisionShape2D.set_deferred("disabled", true)
	
func update_hitbox_offset() -> void:
	var x := hitbox_offset.x
	var y := hitbox_offset.y
	
	var facing := last_direction
	if last_direction.x < 0.0:
		facing = Vector2.LEFT
	elif last_direction.x > 0.0:
		facing = Vector2.RIGHT

	match facing:
		Vector2.LEFT:
			$AttackHitbox.position = Vector2(-x, y)
			$DragHitbox.position = Vector2(-x, y)
			$DartPoint.position = Vector2(-x, y)

			$AttackHitbox/CollisionShape2D.rotation_degrees = 0
			$DragHitbox/CollisionShape2D.rotation_degrees = 0
		Vector2.RIGHT:
			$AttackHitbox.position = Vector2(x, y)
			$DragHitbox.position = Vector2(x, y)
			$DartPoint.position = Vector2(x, y)

			$AttackHitbox/CollisionShape2D.rotation_degrees = 0
			$DragHitbox/CollisionShape2D.rotation_degrees = 0
		Vector2.UP:
			$AttackHitbox.position = Vector2(y, -x)
			$DragHitbox.position = Vector2(y, -x)
			$DartPoint.position = Vector2(y, -x)

			$AttackHitbox/CollisionShape2D.rotation_degrees = 90
			$DragHitbox/CollisionShape2D.rotation_degrees = 90
		Vector2.DOWN:
			$AttackHitbox.position = Vector2(-y, x)
			$DragHitbox.position = Vector2(-y, x)
			$DartPoint.position = Vector2(-y, x)

			$AttackHitbox/CollisionShape2D.rotation_degrees = 90
			$DragHitbox/CollisionShape2D.rotation_degrees = 90


## Handling Drag ##

func drag() -> void:
	is_dragging = true
	$DragHitbox/CollisionShape2D.set_deferred("disabled", false)
	# play_animation("drag", last_direction)

func release() -> void:
	stop_drag_sound()
	$DragHitbox/CollisionShape2D.set_deferred("disabled", true)
	if is_instance_valid(dragged_body):
		if not is_instance_valid(dragged_body_parent):
			dragged_body_parent = get_tree().current_scene
		dragged_body.reparent(dragged_body_parent, true)
		if dragged_body is PhysicsBody2D:
			remove_collision_exception_with(dragged_body)
			dragged_body.remove_collision_exception_with(self)
	dragged_body = null
	dragged_body_parent = null
	drag_axis = Vector2.ZERO

	if !is_dragging and zone_camera.zoom == zone_camera_zoom * camera_zoom_factor:
		var tween := create_tween()
		tween.tween_property(zone_camera, "zoom", zone_camera_zoom, 0.1)

	# play_animation("release", last_direction)

func _on_hitbox_body_entered(body: Node2D) -> void:
	if is_attacking and body.is_in_group("Enemy"):
		print(body.name + " hit")
		body.take_damage(weapon_damage, self)
	elif is_attacking and body != self and not hit_wall_this_swing:      
		hit_wall_this_swing = true                                      
		$Hitwall.post_event()   

func take_damage(damage: int, attacker: Node2D) -> void:
	if health > 0:
		health = maxi(0, health - damage)
		print("player get damage: " + str(damage) + " from " + str(attacker.name))
		if health == 0:                      
			$Death.post_event()               
		else:          
			$TakingDamage.post_event()
		$HitFlashAnime.play("hit")
		emit_signal("health_changed", health)
		if is_instance_valid(attacker) and attacker.is_in_group(&"Enemy"):
			if not GameManager.shown_monster_hints.has(HINT_FIRST_HIT):
				_pending_hint = HINT_FIRST_HIT
		if health == 0:
			GameManager.set_state(GameManager.GameState.GAME_OVER)
			SceneManager.change_scene_with_death_fade.call_deferred(DEATH_SCENE)

func _on_drag_hitbox_body_entered(body: Node2D) -> void:
	if not is_dragging or is_instance_valid(dragged_body) or body == self:
		return
	if body.is_ancestor_of(self) or is_ancestor_of(body):
		return
	if not body.is_in_group(&"Enemy"):
		return

	_drag_body.call_deferred(body)


func _drag_body(body: Node2D) -> void:
	if not is_dragging or is_instance_valid(dragged_body) or not is_instance_valid(body):
		return
	if not body.has_method(&"can_be_dragged") or not body.can_be_dragged():
		return

	var tween := create_tween()
	tween.tween_property(zone_camera, "zoom", zone_camera_zoom * camera_zoom_factor, 0.1)

	dragged_body = body
	dragged_body_parent = body.get_parent()
	var offset := body.global_position - global_position
	drag_axis = Vector2.RIGHT if absf(offset.x) >= absf(offset.y) else Vector2.DOWN
	if body is PhysicsBody2D:
		add_collision_exception_with(body)
		body.add_collision_exception_with(self)
	body.reparent(self, true)
	
	print(body.name + " dragged")
func _on_frame_changed():
	if String($AnimatedSprite2D.animation).begins_with("run_"):
		if $AnimatedSprite2D.frame == 2 or $AnimatedSprite2D.frame == 6:
			$Footstep.post_event()
			
func stop_drag_sound() -> void:
	if drag_sound_playing and is_instance_valid(dragged_body):
		dragged_body.get_node("Monster_Dragging").stop_event()
	drag_sound_playing = false


## Handling Shooting ##

func shoot() -> void:
	var dart_instance = Dart.instantiate()
	get_tree().current_scene.add_child(dart_instance)
	dart_instance.global_position = $DartPoint.global_position
	dart_instance.set_direction(last_direction)
	$DartPoint/Tranquillizer.post_event()


## Tutorial hints (NightHud displays these above the darkness) ##

func queue_inventory_full_hint() -> void:
	if not GameManager.shown_monster_hints.has(HINT_INVENTORY_FULL):
		_pending_hint = HINT_INVENTORY_FULL


func queue_butcher_hint() -> void:
	if not GameManager.shown_monster_hints.has(HINT_BUTCHER):
		_pending_hint = HINT_BUTCHER


## Hints pause the tree mid-action; clear locks so movement isn't stuck afterward.
func restore_after_hint() -> void:
	if is_attacking:
		is_attacking = false
		$AttackHitbox/CollisionShape2D.set_deferred("disabled", true)
	is_shooting = false
	if not is_instance_valid(dragged_body):
		is_dragging = false
		if zone_camera != null and not zone_camera.zoom.is_equal_approx(zone_camera_zoom):
			var tween := create_tween()
			tween.tween_property(zone_camera, "zoom", zone_camera_zoom, 0.1)


func monster_hint_text() -> String:
	if not _pending_hint.is_empty() and not GameManager.shown_monster_hints.has(_pending_hint):
		var pending := _pending_hint
		_pending_hint = ""
		return pending

	if flashlight == null or not flashlight.enabled:
		return ""
	if not flashlight.has_method("beam_coverage"):
		return ""

	var saw_live := false
	var saw_butcher := false
	var retreat_hint := false
	for node in get_tree().get_nodes_in_group(&"Enemy"):
		if not is_instance_valid(node):
			continue
		var half := Vector2(22, 20)
		if node.get("BEAM_HALF_EXTENTS") != null:
			half = node.BEAM_HALF_EXTENTS
		var coverage: float = flashlight.beam_coverage(node.global_position, half)
		if coverage < BEAM_COVERAGE_NEEDED:
			continue
		if node.has_method("needs_butcher") and node.needs_butcher():
			saw_butcher = true
		elif node.has_method("sleep_hint") and node.sleep_hint():
			saw_butcher = true
		elif not bool(node.get("is_dead")):
			saw_live = true
	
	if health == 1 or GameManager.lighter_fluid_seconds < 30.0:
		retreat_hint = true

	if GameManager.collected_meat_count() >= max_meat_count \
			and not GameManager.shown_monster_hints.has(HINT_INVENTORY_FULL):
		return HINT_INVENTORY_FULL
	if retreat_hint and not GameManager.shown_monster_hints.has(HINT_END_NIGHT):
		return HINT_END_NIGHT
	if saw_butcher and not GameManager.shown_monster_hints.has(HINT_BUTCHER):
		return HINT_BUTCHER
	if saw_live and not GameManager.shown_monster_hints.has(HINT_SEE):
		return HINT_SEE
	return ""

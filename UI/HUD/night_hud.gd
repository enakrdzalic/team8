extends CanvasLayer

const UIStyle = preload("res://UI/ui_style.gd")
const MEAT_TEXTURE := preload("res://Assets/Art/Items/Meat.png")
const DART_TEXTURE := preload("res://Assets/Art/Items/Dart.png")

const RESULTS_SCENE := "res://UI/results.tscn"
const FADE_SECONDS := 0.9
const MEAT_POP_SECONDS := 0.12
const MEAT_HOVER_SECONDS := 0.16
const MEAT_FLY_SECONDS := 0.38

const HINT_SLIDE_IN := 0.28
const HINT_HOLD := 5.0
const HINT_FADE_OUT := 0.45
const HINT_SLIDE_PX := 36.0

@onready var end_button: Button = $EndNightButton
@onready var fluid_label: Label = $FluidLabel

@onready var meat_panel: PanelContainer = $MeatPanel
@onready var meat_icon: TextureRect = $MeatPanel/MeatRow/MeatIcon
@onready var meat_count_label: Label = $MeatPanel/MeatRow/MeatCount

@onready var dart_panel: PanelContainer = $DartPanel
@onready var dart_icon: TextureRect = $DartPanel/DartRow/DartIcon
@onready var dart_count_label: Label = $DartPanel/DartRow/DartLeft

@onready var hint_popup: PanelContainer = $HintPopup
@onready var hint_label: Label = $HintPopup/HintLabel
@onready var fade: ColorRect = $Fade

var _ending := false
var _player: Node2D
var _hint_tween: Tween
var _hint_rest_offset_left := 0.0
var _hint_rest_offset_right := 0.0
var _toast_id := 0
var _toast_busy := false
var can_end := false

var heart_list : Array[TextureRect] = []


func _ready() -> void:
	UIStyle.style_button(end_button)
	end_button.focus_mode = Control.FOCUS_NONE
	_style_fluid_label(fluid_label)
	_style_meat_panel()
	_style_dart_panel()
	_style_hint_popup()
	end_button.pressed.connect(_on_end_night_pressed)
	GameManager.player_home_changed.connect(_on_home_changed)
	GameManager.lighter_fluid_changed.connect(_on_fluid_changed)
	GameManager.meat_count_changed.connect(_on_meat_count_changed)
	GameManager.meat_gathered.connect(_on_meat_gathered)
	_player = get_tree().get_first_node_in_group(&"Player") as Node2D
	_player.dart_count_changed.connect(_on_dart_count_changed)
	_player.health_changed.connect(_on_health_changed)
	_refresh_dart(_player.max_dart_count)
	_hint_rest_offset_left = hint_popup.offset_left
	_hint_rest_offset_right = hint_popup.offset_right
	_refresh_fluid()
	_refresh_meat(GameManager.collected_meat_count())
	_refresh_end_button()
	_display_hearts()
	heart_list[0].get_child(0).frame_changed.connect(_on_last_heart_frame)   



func _process(_delta: float) -> void:
	_refresh_fluid()
	_poll_hint_toast()

	if Input.is_action_pressed("confirm") and can_end:
		_on_end_night_pressed()


func _on_fluid_changed(_remaining: float, _maximum: float) -> void:
	_refresh_fluid()


func _refresh_fluid() -> void:
	var time_text := GameManager.format_fluid_time()
	if GameManager.lamp_blackout or GameManager.lighter_fluid_seconds <= 0.0:
		fluid_label.text = "Lighter fluid: empty"
		fluid_label.add_theme_color_override("font_color", Color(0.75, 0.35, 0.28))
	elif GameManager.is_lamp_flickering():
		fluid_label.text = "Lighter fluid: %s" % time_text
		fluid_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.38))
	else:
		fluid_label.text = "Lighter fluid: %s" % time_text
		fluid_label.add_theme_color_override("font_color", UIStyle.CREAM)


func _on_meat_count_changed(count: int) -> void:
	_refresh_meat(count)


func _refresh_meat(count: int) -> void:
	meat_count_label.text = "Meat  %d" % count + "/%d" % _player.max_meat_count


func _on_meat_gathered(world_position: Vector2, count: int) -> void:
	_refresh_meat(count)
	_fly_meat_to_panel(world_position)


func _fly_meat_to_panel(world_position: Vector2) -> void:
	print("FLY MEAT")
	var start := get_viewport().get_canvas_transform() * world_position
	var hover := start + Vector2(0, -42)
	var target := meat_icon.get_global_rect().get_center()

	var flyer := TextureRect.new()
	flyer.texture = MEAT_TEXTURE
	flyer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	flyer.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	flyer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	flyer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flyer.size = Vector2(72, 72)
	flyer.pivot_offset = flyer.size * 0.5
	flyer.scale = Vector2(0.35, 0.35)
	flyer.global_position = start - flyer.pivot_offset
	flyer.z_index = 30
	add_child(flyer)

	var tween := create_tween()
	# Pop up big on screen.
	tween.set_parallel(true)
	tween.tween_property(flyer, "scale", Vector2(1.35, 1.35), MEAT_POP_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(flyer, "global_position", hover - flyer.pivot_offset, MEAT_POP_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# Brief hover / settle.
	tween.chain().tween_property(flyer, "scale", Vector2(1.2, 1.2), MEAT_HOVER_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# Shrink while flying into the meat counter.
	tween.chain().set_parallel(true)
	tween.tween_property(flyer, "global_position", target - flyer.pivot_offset, MEAT_FLY_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(flyer, "scale", Vector2(0.35, 0.35), MEAT_FLY_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(flyer, "modulate:a", 0.75, MEAT_FLY_SECONDS)
	tween.chain().tween_callback(flyer.queue_free)
	tween.tween_callback(_pulse_meat_icon)


func _pulse_meat_icon() -> void:
	$MeatPickup.post_event()
	var tween := create_tween()
	tween.tween_property(meat_icon, "scale", Vector2(1.2, 1.2), 0.08)
	tween.tween_property(meat_icon, "scale", Vector2.ONE, 0.12)

func _on_dart_count_changed(count: int) -> void:
	_refresh_dart(count)

func _refresh_dart(count: int) -> void:
	dart_count_label.text = "Darts  %d" % count + "/%d" % _player.max_dart_count

func _pulse_dart_icon() -> void:
	var tween := create_tween()
	tween.tween_property(dart_icon, "scale", Vector2(1.2, 1.2), 0.08)
	tween.tween_property(dart_icon, "scale", Vector2.ONE, 0.12)

func _on_home_changed(_at_home: bool) -> void:
	_refresh_end_button()


func _refresh_end_button() -> void:
	can_end = GameManager.player_at_home and not _ending
	end_button.visible = can_end
	end_button.disabled = not can_end

func _style_fluid_label(target: Label) -> void:
	UIStyle.apply_pixel_font(target, 26)
	target.add_theme_color_override("font_color", UIStyle.CREAM)
	target.add_theme_color_override("font_outline_color", Color.BLACK)
	target.add_theme_constant_override("outline_size", 6)
	target.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _style_meat_panel() -> void:
	UIStyle.style_panel(meat_panel, true)
	meat_icon.texture = MEAT_TEXTURE
	meat_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	meat_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	meat_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	meat_icon.custom_minimum_size = Vector2(36, 36)
	meat_icon.pivot_offset = Vector2(18, 18)
	UIStyle.apply_pixel_font(meat_count_label, 22)
	meat_count_label.add_theme_color_override("font_color", UIStyle.CREAM)
	meat_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

func _style_dart_panel() -> void:
	UIStyle.style_panel(dart_panel, true)
	dart_icon.texture = DART_TEXTURE
	dart_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dart_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	dart_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dart_icon.custom_minimum_size = Vector2(36, 36)
	dart_icon.pivot_offset = Vector2(18, 18)
	UIStyle.apply_pixel_font(dart_count_label, 22)
	dart_count_label.add_theme_color_override("font_color", UIStyle.CREAM)
	dart_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

func _style_hint_popup() -> void:
	UIStyle.style_panel(hint_popup, true)
	hint_label.custom_minimum_size = Vector2(220, 0)
	UIStyle.style_hint_label(hint_label, 16)
	hint_popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_popup.modulate.a = 0.0


func _poll_hint_toast() -> void:
	if _ending or _toast_busy:
		return
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"Player") as Node2D
	if not is_instance_valid(_player) or not _player.has_method("monster_hint_text"):
		return

	var text: String = _player.monster_hint_text()
	if text.is_empty():
		return
	_show_hint_toast(text)


func _show_hint_toast(text: String) -> void:
	GameManager.shown_monster_hints[text] = true
	_toast_id += 1
	var id := _toast_id
	_toast_busy = true

	if _hint_tween != null and _hint_tween.is_valid():
		_hint_tween.kill()

	hint_label.text = text
	hint_popup.visible = true
	hint_popup.reset_size()
	hint_popup.modulate.a = 0.0
	# Start parked off the right edge, then slide into the resting top-right slot.
	hint_popup.offset_left = _hint_rest_offset_left + HINT_SLIDE_PX + 80.0
	hint_popup.offset_right = _hint_rest_offset_right + HINT_SLIDE_PX + 80.0
	$PopupSound.post_event()
	_hint_tween = create_tween()
	_hint_tween.set_parallel(true)
	_hint_tween.tween_property(hint_popup, "modulate:a", 1.0, HINT_SLIDE_IN).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_hint_tween.tween_property(hint_popup, "offset_left", _hint_rest_offset_left, HINT_SLIDE_IN).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_hint_tween.tween_property(hint_popup, "offset_right", _hint_rest_offset_right, HINT_SLIDE_IN).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await _hint_tween.finished
	if id != _toast_id or _ending:
		return

	# Hard hold — independent of tween chaining, so it can't get skipped.
	await get_tree().create_timer(HINT_HOLD).timeout
	if id != _toast_id or _ending:
		return
	$HintCloseSound.post_event()
	_hint_tween = create_tween()
	_hint_tween.set_parallel(true)
	_hint_tween.tween_property(hint_popup, "modulate:a", 0.0, HINT_FADE_OUT).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_hint_tween.tween_property(hint_popup, "offset_left", _hint_rest_offset_left + HINT_SLIDE_PX, HINT_FADE_OUT).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_hint_tween.tween_property(hint_popup, "offset_right", _hint_rest_offset_right + HINT_SLIDE_PX, HINT_FADE_OUT).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await _hint_tween.finished
	if id != _toast_id:
		return
	hint_popup.visible = false
	_toast_busy = false


func _on_end_night_pressed() -> void:
	if _ending or not GameManager.player_at_home:
		return
	$UI_Click.post_event()
	_ending = true
	_toast_id += 1
	_refresh_end_button()
	if _hint_tween != null and _hint_tween.is_valid():
		_hint_tween.kill()
	hint_popup.visible = false
	_toast_busy = false
	# The fade also swallows clicks while the screen goes dark.
	fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween := create_tween()
	tween.tween_property(fade, "color:a", 1.0, FADE_SECONDS)
	tween.tween_callback(_show_results)


func _show_results() -> void:
	GameManager.finish_night()
	SceneManager.change_scene(RESULTS_SCENE)


func _display_hearts() -> void:
	var heart_container: HBoxContainer = $HeartContainer
	var heart_base_rect: TextureRect = $HeartContainer/HeartRect
	for heart_number in range(_player.health):
		var heart := heart_base_rect.duplicate() as TextureRect
		heart.name = "Heart%d" % heart_number
		heart.show()
		heart_container.add_child(heart)
		heart_list.append(heart)

func _on_health_changed(health: int) -> void:
	var last_heart_sprite = heart_list[health].get_child(0) as AnimatedSprite2D
	last_heart_sprite.play("hit")

	if health == 1:
		heart_list[0].get_child(0).play("danger")
	elif health > 1:
		heart_list[0].get_child(0).play("idle")

func _on_last_heart_frame() -> void:
	var heart_sprite := heart_list[0].get_child(0) as AnimatedSprite2D
	if heart_sprite.animation == &"danger":
		if heart_sprite.frame == 1:
			$HeartBeat.post_event()

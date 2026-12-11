extends CanvasLayer

const UIStyle = preload("res://UI/ui_style.gd")
const MEAT_TEXTURE := preload("res://Assets/Art/Items/Meat.png")
const DART_TEXTURE := preload("res://Assets/Art/Items/Dart.png")

const RESULTS_SCENE := "res://UI/results.tscn"
const FADE_SECONDS := 0.9
const MEAT_POP_SECONDS := 0.12
const MEAT_HOVER_SECONDS := 0.16
const MEAT_FLY_SECONDS := 0.38

const HINT_FADE_IN := 0.25
const HINT_HOLD := 10.0
const HINT_FADE_OUT := 0.4

const START_CAPTIONS := [
	"", # unused — nights are 1-based
	"The townsfolk are starving.\nI should find and butcher the monsters.",
	"This darkness is thick, like a heavy smoke.",
	"Are the distant screams from these monstrosities, or my neighbours?",
	"There are whispers that the darkness is alien to our realm. I intend to find out.",
	"These terrors still roam the streets. Yet, I am filled with hope - it's as if a higher power guides the swing of my cleaver, and steps of my feet.",
	"Some claim the darkness came from the Church. Perhaps Archbishop Cladius may know something about its genesis.",
	"I still live. And those who eat the meat I butcher live as well.",
	"A sharp cleaver is a monster's greatest foil.",
	"No one has seen the Archbishop in days. His timely disappearance leaves me curious.",
	"Do I dare admit I find myself yearning for nutritious, leafy greens?",
	"My thoughts clouded my judgement yesterday night. I adore the taste of bloody red meat. ",
	"I hope my efforts will not be in vain.",
	"Reality and nightmare blend more and more together. ",
	"I am ashamed to admit this, but perhaps I do miss a juicy stick of celery.",
	"I will be as unrelenting as the night which oppresses us.",
	"I quiver at the thought that someone might think this is the incubation of some game...",
	"If only there was a shop open 7 days a week, 11 hours a night, that sold seaweed-wrapped delicacies from the East...",
	"I shall rename my own shop to Seven... Eleven. Actually, perhaps not. That's too 'on the nose'.",
	"Cleaveholm will endure. I will make sure of it.",
	"This unrelenting terror has rendered me speechless.",
]
const START_CAPTION_DELAY := 2.8
const START_CAPTION_FADE_IN := 1.4
const START_CAPTION_HOLD := 3.5
const START_CAPTION_FADE_OUT := 1.2
const START_CAPTION_KEY := "start_caption"

@onready var home_actions: HBoxContainer = $HomeActions
@onready var end_button: Button = $HomeActions/EndNightButton
@onready var store_button: Button = $HomeActions/StoreLootButton
@onready var fluid_label: Label = $FluidLabel

@onready var inventory_box: PanelContainer = $InventoryBox
@onready var inventory_title: Label = $InventoryBox/InventoryBody/InventoryTitle
@onready var meat_icon: TextureRect = $InventoryBox/InventoryBody/MeatRow/MeatIcon
@onready var meat_count_label: Label = $InventoryBox/InventoryBody/MeatRow/MeatCount
@onready var dart_icon: TextureRect = $InventoryBox/InventoryBody/DartRow/DartIcon
@onready var dart_count_label: Label = $InventoryBox/InventoryBody/DartRow/DartLeft

@onready var storage_box: PanelContainer = $StorageBox
@onready var storage_title: Label = $StorageBox/StorageBody/StorageTitle
@onready var storage_monster_label: Label = $StorageBox/StorageBody/MonsterRow/MonsterCount
@onready var storage_meat_label: Label = $StorageBox/StorageBody/StoredMeatRow/StoredMeatCount

@onready var hint_dim: ColorRect = $HintDim
@onready var hint_root: VBoxContainer = $HintRoot
@onready var hint_timer_bar: ProgressBar = $HintRoot/HintTimerBar
@onready var hint_popup: PanelContainer = $HintRoot/HintPopup
@onready var hint_label: Label = $HintRoot/HintPopup/HintBody/HintLabel
@onready var got_it_button: Button = $HintRoot/HintPopup/HintBody/GotItButton
@onready var start_caption: Label = $StartCaption
@onready var fade: ColorRect = $Fade

var _ending := false
var _player: Node2D
var _hint_tween: Tween
var _timer_tween: Tween
var _toast_id := 0
var _toast_busy := false
var _hint_paused_tree := false
var _end_flash_tween: Tween
var _storage_tween: Tween
var _has_left_home := false
var _storage_revealed := false
var _start_caption_showing := false
var can_end := false
var can_store := false

var heart_list : Array[TextureRect] = []


func _ready() -> void:
	_style_end_night_button()
	_style_store_loot_button()
	_style_fluid_label(fluid_label)
	_style_inventory_box()
	_style_storage_box()
	_style_hint_popup()
	if got_it_button != null:
		got_it_button.pressed.connect(_on_got_it_pressed)
	end_button.pressed.connect(_on_end_night_pressed)
	store_button.pressed.connect(_on_store_loot_pressed)
	GameManager.player_home_changed.connect(_on_home_changed)
	GameManager.lighter_fluid_changed.connect(_on_fluid_changed)
	GameManager.meat_count_changed.connect(_on_meat_count_changed)
	GameManager.meat_gathered.connect(_on_meat_gathered)
	GameManager.storage_changed.connect(_on_storage_changed)
	_player = get_tree().get_first_node_in_group(&"Player") as Node2D
	_player.dart_count_changed.connect(_on_dart_count_changed)
	_player.health_changed.connect(_on_health_changed)
	_refresh_dart(_player.max_dart_count)
	_refresh_fluid()
	_refresh_meat(GameManager.collected_meat_count())
	_refresh_storage(GameManager.stored_butchered_count(), GameManager.stored_monster_count())
	_refresh_home_actions()
	_display_hearts()
	heart_list[0].get_child(0).frame_changed.connect(_on_last_heart_frame)   

	_style_start_caption()
	_maybe_show_start_caption()


func _process(_delta: float) -> void:
	_refresh_fluid()
	_poll_hint_toast()
	if GameManager.player_at_home:
		_refresh_store_button()

	if _toast_busy and Input.is_action_just_pressed("dismiss_hint"):
		_on_got_it_pressed()
		return

	if Input.is_action_just_pressed("store_loot") and can_store:
		_on_store_loot_pressed()
		return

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
	_refresh_home_actions()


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

func _on_home_changed(at_home: bool) -> void:
	if not at_home:
		_has_left_home = true
	_refresh_home_actions()


func _refresh_home_actions() -> void:
	_refresh_store_button()
	_refresh_end_button()


func _refresh_store_button() -> void:
	can_store = GameManager.player_at_home and not _ending and _home_has_loot_to_store()
	store_button.visible = can_store
	store_button.disabled = not can_store


func _home_has_loot_to_store() -> bool:
	if GameManager.collected_meat_count() > 0:
		return true
	if is_instance_valid(_player) and _player.has_method("has_storable_drag_loot") \
			and _player.has_storable_drag_loot():
		return true
	var zone := get_tree().get_first_node_in_group(&"MeatDropZone")
	return zone != null and zone.has_method("has_storable_sleepers") and zone.has_storable_sleepers()


func _refresh_end_button() -> void:
	var was_visible := end_button.visible
	# Only after the player has left base once — not at night start while still home.
	# Also stay hidden while the opening bottom caption is on screen.
	can_end = (
		_has_left_home
		and GameManager.player_at_home
		and not _ending
		and not _start_caption_showing
	)
	end_button.visible = can_end
	end_button.disabled = not can_end
	if can_end and not was_visible:
		_flash_end_button()


func _style_end_night_button() -> void:
	# Match meat/dart panel look: bordered dark panel, cream text.
	UIStyle.style_button(end_button, 22, true)
	end_button.focus_mode = Control.FOCUS_NONE
	end_button.custom_minimum_size = Vector2(280, 56)


func _style_store_loot_button() -> void:
	UIStyle.style_button(store_button, 22, true)
	store_button.focus_mode = Control.FOCUS_NONE
	store_button.custom_minimum_size = Vector2(300, 56)


## Bank inventory meat, a hauled body, and any storable monsters near the shop.
func _deposit_all_loot() -> void:
	GameManager.deposit_meat()
	if is_instance_valid(_player) and _player.has_method("store_drag_loot_at_home"):
		_player.store_drag_loot_at_home()
	var zone := get_tree().get_first_node_in_group(&"MeatDropZone")
	if zone != null and zone.has_method("store_overlapping_sleepers"):
		zone.store_overlapping_sleepers()


func _on_store_loot_pressed() -> void:
	if not can_store:
		return
	$MeatDeposit.post_event()
	_deposit_all_loot()
	_refresh_home_actions()


func _style_start_caption() -> void:
	UIStyle.apply_pixel_font(start_caption, 24)
	start_caption.add_theme_color_override("font_color", UIStyle.CREAM)
	start_caption.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	start_caption.add_theme_constant_override("outline_size", 6)
	start_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	start_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	start_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	start_caption.modulate.a = 0.0
	start_caption.visible = false


func _caption_for_night() -> String:
	var i := GameManager.night
	if i < 0 or i >= START_CAPTIONS.size():
		return ""
	return START_CAPTIONS[i]


func _maybe_show_start_caption() -> void:
	var text := _caption_for_night()
	if text.is_empty():
		return
	var key := "%s_%d" % [START_CAPTION_KEY, GameManager.night]
	if GameManager.shown_monster_hints.has(key):
		return
	GameManager.shown_monster_hints[key] = true
	# Wait out the night fade-in, then sit in silence before the caption appears.
	while get_tree().paused and not _ending:
		await get_tree().create_timer(0.1, true, false, true).timeout
	if _ending:
		return
	await get_tree().create_timer(START_CAPTION_DELAY, true, false, true).timeout
	if _ending or _toast_busy:
		# If a real hint stole the moment, skip — don't stack.
		return
	_start_caption_showing = true
	_refresh_end_button()
	start_caption.text = text
	start_caption.visible = true
	start_caption.modulate.a = 0.0
	# Sit just above the bottom edge, then ease up slightly while fading in.
	start_caption.offset_top = -54.0
	start_caption.offset_bottom = -8.0
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.set_parallel(true)
	tween.tween_property(start_caption, "modulate:a", 1.0, START_CAPTION_FADE_IN).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(start_caption, "offset_top", -78.0, START_CAPTION_FADE_IN).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(start_caption, "offset_bottom", -16.0, START_CAPTION_FADE_IN).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await tween.finished
	await get_tree().create_timer(START_CAPTION_HOLD, true, false, true).timeout
	var fade_out := create_tween()
	fade_out.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade_out.tween_property(start_caption, "modulate:a", 0.0, START_CAPTION_FADE_OUT).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await fade_out.finished
	start_caption.visible = false
	_start_caption_showing = false
	_refresh_end_button()


func _flash_end_button() -> void:
	# Soft fade-in only — no bright yellow pulses.
	if _end_flash_tween != null and _end_flash_tween.is_valid():
		_end_flash_tween.kill()
	end_button.modulate = Color(1, 1, 1, 0.35)
	_end_flash_tween = create_tween()
	_end_flash_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_end_flash_tween.tween_property(end_button, "modulate:a", 1.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _style_fluid_label(target: Label) -> void:
	UIStyle.apply_pixel_font(target, 26)
	target.add_theme_color_override("font_color", UIStyle.CREAM)
	target.add_theme_color_override("font_outline_color", Color.BLACK)
	target.add_theme_constant_override("outline_size", 6)
	target.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _style_inventory_box() -> void:
	UIStyle.style_panel(inventory_box, true)
	UIStyle.apply_pixel_font(inventory_title, 24)
	inventory_title.add_theme_color_override("font_color", UIStyle.CREAM)
	meat_icon.texture = MEAT_TEXTURE
	meat_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	meat_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	meat_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	meat_icon.custom_minimum_size = Vector2(40, 40)
	meat_icon.pivot_offset = Vector2(20, 20)
	UIStyle.apply_pixel_font(meat_count_label, 24)
	meat_count_label.add_theme_color_override("font_color", UIStyle.CREAM)
	meat_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dart_icon.texture = DART_TEXTURE
	dart_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dart_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	dart_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dart_icon.custom_minimum_size = Vector2(40, 40)
	dart_icon.pivot_offset = Vector2(20, 20)
	UIStyle.apply_pixel_font(dart_count_label, 24)
	dart_count_label.add_theme_color_override("font_color", UIStyle.CREAM)
	dart_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _style_storage_box() -> void:
	UIStyle.style_panel(storage_box, true)
	UIStyle.apply_pixel_font(storage_title, 24)
	storage_title.add_theme_color_override("font_color", UIStyle.CREAM)
	UIStyle.apply_pixel_font(storage_monster_label, 24)
	storage_monster_label.add_theme_color_override("font_color", UIStyle.CREAM)
	UIStyle.apply_pixel_font(storage_meat_label, 24)
	storage_meat_label.add_theme_color_override("font_color", UIStyle.CREAM)
	storage_box.visible = false
	storage_box.modulate.a = 0.0


func _on_storage_changed(meat_count: int, monster_count: int) -> void:
	_refresh_storage(meat_count, monster_count)


func _refresh_storage(meat_count: int, monster_count: int) -> void:
	storage_meat_label.text = "Meat  %d" % meat_count
	storage_monster_label.text = "Monsters  %d" % monster_count
	var has_storage := meat_count > 0 or monster_count > 0
	if has_storage and not _storage_revealed:
		_reveal_storage_box()
	elif has_storage:
		storage_box.visible = true
		storage_box.modulate.a = 1.0


func _reveal_storage_box() -> void:
	_storage_revealed = true
	storage_box.visible = true
	storage_box.modulate.a = 0.0
	if _storage_tween != null and _storage_tween.is_valid():
		_storage_tween.kill()
	_storage_tween = create_tween()
	_storage_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_storage_tween.tween_property(storage_box, "modulate:a", 1.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _style_hint_popup() -> void:
	if hint_popup == null or hint_label == null or got_it_button == null or hint_root == null:
		push_error("NightHud hint nodes missing — check HintRoot paths in night_hud.tscn")
		return
	UIStyle.style_panel(hint_popup, true)
	# Roomier inner padding than the default menu panel.
	var panel := hint_popup.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	if panel != null:
		panel.content_margin_left = 28
		panel.content_margin_right = 28
		panel.content_margin_top = 24
		panel.content_margin_bottom = 22
		hint_popup.add_theme_stylebox_override("panel", panel)
	hint_label.custom_minimum_size = Vector2(760, 0)
	UIStyle.style_hint_label(hint_label, 28)
	hint_label.add_theme_constant_override("line_spacing", 10)
	UIStyle.style_button(got_it_button, 26, true)
	got_it_button.text = "Got it [Space]"
	got_it_button.focus_mode = Control.FOCUS_ALL
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_root.modulate.a = 0.0
	hint_dim.modulate.a = 0.0
	hint_timer_bar.max_value = 1.0
	hint_timer_bar.value = 1.0
	hint_timer_bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = UIStyle.CREAM
	fill.set_corner_radius_all(4)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.12, 0.12, 0.14, 0.95)
	bg.set_corner_radius_all(4)
	hint_timer_bar.add_theme_stylebox_override("fill", fill)
	hint_timer_bar.add_theme_stylebox_override("background", bg)


func _poll_hint_toast() -> void:
	if _ending or _toast_busy:
		return
	if get_tree().paused:
		return
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"Player") as Node2D
	if not is_instance_valid(_player) or not _player.has_method("monster_hint_text"):
		return

	var text: String = _player.monster_hint_text()
	if text.is_empty():
		return
	_show_hint_toast(text)


func _pause_for_hint() -> void:
	if get_tree().paused:
		return
	get_tree().paused = true
	_hint_paused_tree = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _resume_after_hint() -> void:
	if not _hint_paused_tree:
		return
	_hint_paused_tree = false
	# Don't unpause over the real pause menu.
	if GameManager.current_state == GameManager.GameState.PAUSED:
		return
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func _kill_hint_tweens() -> void:
	if _hint_tween != null and _hint_tween.is_valid():
		_hint_tween.kill()
	if _timer_tween != null and _timer_tween.is_valid():
		_timer_tween.kill()


func _on_got_it_pressed() -> void:
	if not _toast_busy or _ending:
		return
	$UI_Click.post_event()
	_toast_id += 1
	_dismiss_hint()


func _dismiss_hint() -> void:
	_kill_hint_tweens()
	hint_root.visible = false
	hint_dim.visible = false
	hint_root.modulate.a = 0.0
	hint_dim.modulate.a = 0.0
	_toast_busy = false
	_resume_after_hint()
	if is_instance_valid(_player) and _player.has_method("restore_after_hint"):
		_player.restore_after_hint()


func _show_hint_toast(text: String) -> void:
	GameManager.shown_monster_hints[text] = true
	_toast_id += 1
	var id := _toast_id
	_toast_busy = true

	$PopupSound.post_event()
	_kill_hint_tweens()
	_pause_for_hint()
	hint_label.text = text
	hint_timer_bar.value = 1.0
	hint_dim.visible = true
	hint_root.visible = true
	hint_root.modulate.a = 0.0
	hint_dim.modulate.a = 0.0
	got_it_button.disabled = false
	got_it_button.grab_focus()

	_hint_tween = create_tween()
	_hint_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_hint_tween.set_parallel(true)
	_hint_tween.tween_property(hint_dim, "modulate:a", 1.0, HINT_FADE_IN).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_hint_tween.tween_property(hint_root, "modulate:a", 1.0, HINT_FADE_IN).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await _hint_tween.finished
	if id != _toast_id or _ending:
		if id == _toast_id:
			_dismiss_hint()
		return

	_timer_tween = create_tween()
	_timer_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_timer_tween.tween_property(hint_timer_bar, "value", 0.0, HINT_HOLD).set_trans(Tween.TRANS_LINEAR)
	await _timer_tween.finished
	if id != _toast_id or _ending:
		if id == _toast_id:
			_dismiss_hint()
		return
	$HintCloseSound.post_event()
	_hint_tween = create_tween()
	_hint_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_hint_tween.set_parallel(true)
	_hint_tween.tween_property(hint_dim, "modulate:a", 0.0, HINT_FADE_OUT).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_hint_tween.tween_property(hint_root, "modulate:a", 0.0, HINT_FADE_OUT).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await _hint_tween.finished
	if id != _toast_id:
		return
	_dismiss_hint()


func _on_end_night_pressed() -> void:
	if _ending or not GameManager.player_at_home:
		return
	$UI_Click.post_event()
	_ending = true
	_toast_id += 1
	# Same sweep as Store Loot — don't leave meat/monsters on the table.
	_deposit_all_loot()
	_refresh_home_actions()
	_dismiss_hint()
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

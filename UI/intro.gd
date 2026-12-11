extends Control

const UIStyle = preload("res://UI/ui_style.gd")

const PAGES: PackedStringArray = [
	"5 days ago, an oppressive darkness enveloped the town of Cleaveholm - and within it, terrifying unimaginable horrors thought only to exist in nightmares.",
	"Those who managed to flee barricaded Cleaveholm's gates behind them. Those left behind hide in the safety of their homes, trapped and growing hungrier by the day.",
	"Reeve Rainer, the town's only meat butcher, decides to stand up against the forces of darkness. Armed only with his butcher's cleaver, he ventures into the night to slay the roaming monstrosities, feed the hungry townsfolk, and find the source of evil which plagues his once peaceful town.",
]
const NEXT_LABEL := "Next [Space]"
const BEGIN_LABEL := "Begin first night [Space]"
const MAIN_SCENE := "res://main.tscn"
const CHAR_SECONDS := 0.036
const SIDE_PAD := 180.0

@onready var story: Label = $Story
@onready var button: Button = $ContinueButton

var _page := 0
var _tween: Tween
var _done := false
var _last_count := 0
var _starting := false
var _typing_active := false
var _page_text := ""


func _ready() -> void:
	UIStyle.apply_pixel_font(story, 32)
	UIStyle.style_button(button, 32, true)
	UIStyle.apply_pixel_font(button, 32)
	# Left-aligned so new characters type in place instead of recentering the line.
	story.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	story.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.pressed.connect(_on_continue_pressed)
	_fit_story_width()
	# Let anchors/size settle, then start page 1.
	await get_tree().process_frame
	_fit_story_width()
	_show_page(0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready():
		_fit_story_width()


func _fit_story_width() -> void:
	if story == null:
		return
	var view_w := get_viewport().get_visible_rect().size.x
	var pad := SIDE_PAD
	story.offset_left = pad
	story.offset_right = -pad
	# Keep a real max width so autowrap always has something to wrap against.
	story.custom_minimum_size = Vector2(maxf(view_w - pad * 2.0, 100.0), 0.0)


func _input(event: InputEvent) -> void:
	if _starting or not event.is_pressed() or event.is_echo():
		return
	var space: bool = event.is_action_pressed("dismiss_hint") or event.is_action_pressed("ui_accept")
	var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	if not _done:
		if not space and not click:
			return
		get_viewport().set_input_as_handled()
		_finish_typing()
		return
	if space and not button.disabled:
		get_viewport().set_input_as_handled()
		_on_continue_pressed()


func _show_page(index: int) -> void:
	_page = clampi(index, 0, PAGES.size() - 1)
	_done = false
	_typing_active = false
	_last_count = 0
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_fit_story_width()
	_page_text = PAGES[_page]
	story.text = _page_text
	# Force a shape pass at full length first so wrap lines are locked, then hide.
	# Keep typing sounds off during this pass or _last_count jumps to the full length.
	story.visible_characters = -1
	story.queue_redraw()
	await get_tree().process_frame
	story.visible_characters = 0
	_last_count = 0
	_typing_active = true
	button.visible = false
	button.disabled = false
	button.text = BEGIN_LABEL if _page >= PAGES.size() - 1 else NEXT_LABEL
	_tween = create_tween()
	_tween.tween_interval(0.35)
	_tween.tween_property(story, "visible_characters", _page_text.length(), _page_text.length() * CHAR_SECONDS)
	_tween.finished.connect(_finish_typing)


func _finish_typing() -> void:
	if _done:
		return
	_done = true
	_typing_active = false
	if _tween != null and _tween.is_valid() and _tween.is_running():
		_tween.kill()
	story.visible_characters = -1
	button.visible = true
	button.modulate.a = 0.0
	button.grab_focus()
	var appear := create_tween()
	appear.tween_property(button, "modulate:a", 1.0, 0.2)


func _on_continue_pressed() -> void:
	if _starting:
		return
	$UI_Click.post_event()
	if _page < PAGES.size() - 1:
		_show_page(_page + 1)
		return
	_starting = true
	button.disabled = true
	Wwise.post_event("Stop_Intro_BG", $Intro_Music)
	await get_tree().create_timer(0.5).timeout
	await get_tree().process_frame
	GameManager.new_game()
	GameManager.fade_from_black = true
	GameManager.set_state(GameManager.GameState.PLAYING)
	SceneManager.change_scene(MAIN_SCENE)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(_delta: float) -> void:
	if not _typing_active or _page_text.is_empty():
		return
	var count := story.visible_characters
	if count < 0:
		return
	if count > _last_count:
		var letter := _page_text.substr(mini(count, _page_text.length()) - 1, 1)
		if letter != " " and letter != "\n":
			$UI_Typing.post_event()
		_last_count = count

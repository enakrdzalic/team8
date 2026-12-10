extends Control

const UIStyle = preload("res://UI/ui_style.gd")
const MAIN_MENU := "res://UI/start_screen.tscn"
const FADE_IN_SECONDS := 0.35
const SECONDS_PER_CHARACTER := 0.2

@onready var message: Label = $ReportScroll/Message
@onready var next_button: Button = $NextButton

var _typing: Tween


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	message.visible_characters = 0
	next_button.hide()
	UIStyle.style_button(next_button, 32, true)
	next_button.pressed.connect(_on_next_pressed)

	var cover := ColorRect.new()
	cover.color = Color.BLACK
	add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fade := create_tween()
	fade.tween_property(cover, "modulate:a", 0.0, FADE_IN_SECONDS)
	fade.tween_callback(cover.queue_free)
	_start_typing()


func _start_typing() -> void:
	var character_count := message.get_total_character_count()
	_typing = create_tween()
	_typing.tween_method(
		_reveal_characters, 0, character_count, character_count * SECONDS_PER_CHARACTER
	)
	_typing.finished.connect(_finish_typing)


func _reveal_characters(count: int) -> void:
	if count <= message.visible_characters:
		return

	var revealed := message.text.substr(message.visible_characters, count - message.visible_characters)
	message.visible_characters = count
	if not revealed.strip_edges().is_empty():
		$UI_Typing.post_event()


func _input(event: InputEvent) -> void:
	if _typing == null or next_button.visible or not event.is_pressed() or event.is_echo():
		return
	if not (event is InputEventKey or event is InputEventMouseButton
			or event is InputEventJoypadButton or event is InputEventScreenTouch):
		return

	get_viewport().set_input_as_handled()
	_typing.kill()
	_finish_typing()


func _finish_typing() -> void:
	message.visible_characters = -1
	next_button.show()
	next_button.grab_focus()


func _on_next_pressed() -> void:
	$UI_Click.post_event()
	next_button.disabled = true
	GameManager.new_game()
	GameManager.set_state(GameManager.GameState.MAIN_MENU)
	SceneManager.change_scene(MAIN_MENU)

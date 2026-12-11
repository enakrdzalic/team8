extends Control

const UIStyle = preload("res://UI/ui_style.gd")
const TITLE_SCENE := "res://UI/start_screen.tscn"

@onready var resume_button: Button = $MarginContainer/VBoxContainer/Resume
@onready var quit_button: Button = $MarginContainer/VBoxContainer/Quit

var previous_mouse_mode := Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	UIStyle.style_button(resume_button, 32, true)
	UIStyle.style_button(quit_button, 32, true)
	resume_button.pressed.connect(_resume_game)
	quit_button.pressed.connect(_quit_to_title)


func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if visible:
		_resume_game()
	elif GameManager.current_state == GameManager.GameState.PLAYING and not get_tree().paused:
		previous_mouse_mode = Input.mouse_mode
		GameManager.set_state(GameManager.GameState.PAUSED)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		show()
		resume_button.grab_focus()
	else:
		return
	get_viewport().set_input_as_handled()


func _resume_game() -> void:
	$UI_Click.post_event()
	resume_button.release_focus()
	quit_button.release_focus()
	hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameManager.set_state(GameManager.GameState.PLAYING)


func _quit_to_title() -> void:
	$UI_Click.post_event()
	await get_tree().create_timer(0.2).timeout
	await get_tree().process_frame
	GameManager.set_state(GameManager.GameState.MAIN_MENU)
	SceneManager.change_scene(TITLE_SCENE)

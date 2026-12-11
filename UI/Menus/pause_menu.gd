extends Control

const UIStyle = preload("res://UI/ui_style.gd")
const TITLE_SCENE := "res://UI/start_screen.tscn"

@onready var main_menu_button: Button = $Center/Buttons/MainMenuButton
@onready var continue_button: Button = $Center/Buttons/ContinueButton

var previous_mouse_mode := Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	UIStyle.style_button(main_menu_button, 32, true)
	UIStyle.style_button(continue_button, 32, true)
	main_menu_button.pressed.connect(_quit_to_title)
	continue_button.pressed.connect(_on_continue_pressed)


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
		continue_button.grab_focus()
	else:
		return
	get_viewport().set_input_as_handled()


func _on_continue_pressed() -> void:
	$UI_Click.post_event()
	_resume_game()


func _resume_game() -> void:
	main_menu_button.release_focus()
	continue_button.release_focus()
	hide()
	Input.mouse_mode = previous_mouse_mode
	GameManager.set_state(GameManager.GameState.PLAYING)


func _quit_to_title() -> void:
	main_menu_button.disabled = true
	continue_button.disabled = true
	$UI_Click.post_event()
	await get_tree().create_timer(0.2).timeout
	await get_tree().process_frame
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameManager.set_state(GameManager.GameState.MAIN_MENU)
	SceneManager.change_scene(TITLE_SCENE)

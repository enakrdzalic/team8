extends Control

const TITLE_SCENE := "res://UI/start_screen.tscn"

@onready var button: Button = $Button

func _on_button_pressed() -> void:
    button.disabled = true
    $UI_Click.post_event()
    await get_tree().create_timer(0.2).timeout
    await get_tree().process_frame
    SceneManager.change_scene(TITLE_SCENE)

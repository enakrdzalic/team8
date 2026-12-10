extends Node

signal music_state_changed(state: StringName)

const INTERMISSION_AUDIO := preload("res://UI/intermission_audio.tscn")
const RESULTS_SCENE := "res://UI/results.tscn"
const UPGRADE_SCENE := "res://UI/upgrade_page.tscn"

var current_music_state: StringName = &"exploration"
var _intermission_audio: Node


func _ready() -> void:
    get_tree().scene_changed.connect(_on_scene_changed)


func _on_scene_changed() -> void:
    var path := get_tree().current_scene.scene_file_path
    if path == RESULTS_SCENE or path == UPGRADE_SCENE:
        if _intermission_audio == null:
            _intermission_audio = INTERMISSION_AUDIO.instantiate()
            add_child(_intermission_audio)
    elif _intermission_audio != null:
        remove_child(_intermission_audio)
        _intermission_audio.queue_free()
        _intermission_audio = null

func set_music_state(state: StringName) -> void:
    if current_music_state == state:
        return

    current_music_state = state
    music_state_changed.emit(state)

    # Later: update the FMOD music event parameter

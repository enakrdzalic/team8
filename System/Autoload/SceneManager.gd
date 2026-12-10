extends Node

signal scene_change_started(path: String)
signal scene_change_failed(path: String)

const DEATH_TRANSITION := preload("res://Material/death_transition.gdshader")
const DEATH_FADE_SECONDS := 0.85

func change_scene(path: String) -> void:
    scene_change_started.emit(path)

    get_tree().paused = false

    var error := get_tree().change_scene_to_file(path)

    if error != OK:
        push_error("Cannot load scene: " + path)
        scene_change_failed.emit(path)


func change_scene_with_death_fade(path: String) -> void:
    var layer := CanvasLayer.new()
    layer.layer = 129
    get_tree().current_scene.add_child(layer)

    var screen_copy := BackBufferCopy.new()
    screen_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
    layer.add_child(screen_copy)

    var effect := ShaderMaterial.new()
    effect.shader = DEATH_TRANSITION
    var cover := ColorRect.new()
    cover.material = effect
    layer.add_child(cover)
    cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    get_tree().paused = true
    var tween := layer.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
    var apply_progress := func(progress: float) -> void:
        effect.set_shader_parameter("progress", progress)
    tween.tween_method(apply_progress, 0.0, 1.0, DEATH_FADE_SECONDS)
    await tween.finished
    layer.queue_free()
    change_scene(path)

extends Node2D

# About 95% dark. Lights add back on top of this, so the beam can still read clearly.
const DARK := Color(0.05, 0.05, 0.06)

@onready var darkness: CanvasModulate = $CanvasModulate

var flashlight: PointLight2D


func _ready() -> void:
	flashlight = get_parent().get_node("Player/Flashlight")
	GameManager.lighter_fluid_depleted.connect(_on_fluid_depleted)
	# Nights stay dark; the lamp is the only light, and it burns fluid.
	darkness.color = DARK
	_apply_lamp(GameManager.has_lighter_fluid())
	# Lamp toggle UI removed — keep the button node hidden if present.
	var button := get_node_or_null("UI/FlashlightButton") as BaseButton
	if button != null:
		button.visible = false
		button.disabled = true


func _process(delta: float) -> void:
	if flashlight == null:
		return
	if flashlight.enabled and GameManager.has_lighter_fluid():
		GameManager.drain_lighter_fluid(delta)
		_update_flicker()
	elif flashlight.enabled and not GameManager.has_lighter_fluid():
		_force_blackout()
	else:
		if flashlight.has_method("set_flicker_strength"):
			flashlight.set_flicker_strength(0.0)


func _apply_lamp(on: bool) -> void:
	darkness.color = DARK
	flashlight.enabled = on and GameManager.has_lighter_fluid()
	_update_flicker()


func _on_fluid_depleted() -> void:
	_force_blackout()


func _force_blackout() -> void:
	_apply_lamp(false)


func _update_flicker() -> void:
	if flashlight == null or not flashlight.has_method("set_flicker_strength"):
		return
	if not flashlight.enabled or not GameManager.is_lamp_flickering():
		flashlight.set_flicker_strength(0.0)
		return
	var span := GameManager.FLICKER_THRESHOLD_SECONDS
	var remaining := GameManager.lighter_fluid_seconds
	# 0 at 30s left, 1 as it hits empty — flicker gets worse as oil dies.
	var strength := 1.0 - clampf(remaining / span, 0.0, 1.0)
	flashlight.set_flicker_strength(strength)

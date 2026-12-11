extends Control

const UIStyle = preload("res://UI/ui_style.gd")
const PLAYER_SCENE = preload("res://Entities/Player/player.tscn")
const MAIN_SCENE := "res://main.tscn"

@onready var money_label: Label = $Label
@onready var next_button: Button = $NextButton
@onready var upgrade_buttons: Dictionary[GameManager.Upgrade, Button] = {
	GameManager.Upgrade.HEALTH: $HBoxContainer/HealthUpgrade,
	GameManager.Upgrade.DAMAGE: $HBoxContainer/WeaponUpgrade,
	GameManager.Upgrade.DART: $HBoxContainer/DartUpgrade,
	GameManager.Upgrade.LAMP: $HBoxContainer/LampUpgrade,
}

var _base_health: int
var _base_damage: float
var _base_darts: int


func _ready() -> void:
	var base_player = PLAYER_SCENE.instantiate()
	_base_health = base_player.health
	_base_damage = base_player.weapon_damage
	_base_darts = base_player.max_dart_count
	base_player.free()
	UIStyle.apply_pixel_font(money_label, 32)
	money_label.add_theme_color_override("font_color", UIStyle.CREAM)
	UIStyle.style_button(next_button, 32, true)
	UIStyle.apply_pixel_font(next_button, 32)
	next_button.pressed.connect(_on_next_pressed)
	for upgrade in upgrade_buttons:
		var button := upgrade_buttons[upgrade]
		UIStyle.style_button(button, 24, true)
		UIStyle.apply_pixel_font(button, 24)
		button.add_theme_stylebox_override("disabled", button.get_theme_stylebox("normal"))
		button.add_theme_color_override("font_disabled_color", Color(UIStyle.CREAM, 0.55))
		button.pressed.connect(_on_upgrade_pressed.bind(upgrade))
	_refresh_shop()
	next_button.text = "Next Night [Space]"
	next_button.grab_focus()


func _input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo() or next_button.disabled:
		return
	if not (event.is_action_pressed("dismiss_hint") or event.is_action_pressed("ui_accept")):
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus != null and focus != next_button:
		return
	get_viewport().set_input_as_handled()
	_on_next_pressed()


func _refresh_shop() -> void:
	money_label.text = "Total money: $%.2f" % GameManager.total_money
	var health := _base_health + GameManager.upgrade_level(GameManager.Upgrade.HEALTH)
	var damage := _base_damage + GameManager.upgrade_level(GameManager.Upgrade.DAMAGE) * GameManager.DAMAGE_PER_UPGRADE
	var darts := _base_darts + GameManager.upgrade_level(GameManager.Upgrade.DART)
	var lamp_time := GameManager.format_fluid_time(GameManager.next_night_fluid_seconds())
	upgrade_buttons[GameManager.Upgrade.HEALTH].text = "Health +1\nCurrent: %d" % health
	upgrade_buttons[GameManager.Upgrade.DAMAGE].text = "Damage +%.1f\nCurrent: %.1f" % [
		GameManager.DAMAGE_PER_UPGRADE, damage,
	]
	upgrade_buttons[GameManager.Upgrade.DART].text = "Dart +1\nCurrent: %d" % darts
	upgrade_buttons[GameManager.Upgrade.LAMP].text = "Lamp +%.0f sec\nCurrent: %s" % [
		GameManager.LAMP_UPGRADE_SECONDS, lamp_time,
	]
	for upgrade in upgrade_buttons:
		var button := upgrade_buttons[upgrade]
		button.text += "\nNext: $%.2f" % GameManager.upgrade_cost(upgrade)
		button.disabled = not GameManager.can_buy_upgrade(upgrade)


func _on_upgrade_pressed(upgrade: GameManager.Upgrade) -> void:
	if not GameManager.buy_upgrade(upgrade):
		return
	$Cash_Register.post_event()
	_refresh_shop()
	if upgrade_buttons[upgrade].disabled:
		next_button.grab_focus()


func _on_next_pressed() -> void:
	if next_button.disabled:
		return
	next_button.disabled = true
	$UI_Click.post_event()
	GameManager.start_next_night()
	GameManager.fade_from_black = true
	GameManager.set_state(GameManager.GameState.PLAYING)
	SceneManager.change_scene(MAIN_SCENE)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

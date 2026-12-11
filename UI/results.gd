extends Control

const UIStyle = preload("res://UI/ui_style.gd")

const UPGRADE_SCENE := "res://UI/upgrade_page.tscn"
const CHAR_SECONDS := 0.03

@onready var report: Label = $ReportCenter/Report
@onready var button: Button = $NextButton

var _tween: Tween
var _done := false
var _last_count := 0
var _in_money := false

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	report.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	report.autowrap_mode = TextServer.AUTOWRAP_OFF
	report.text = _build_report()
	report.visible_characters = 0
	UIStyle.apply_pixel_font(report, 32)
	UIStyle.style_button(button, 32, true)
	UIStyle.apply_pixel_font(button, 32)
	button.pressed.connect(_on_upgrade_pressed)
	_tween = create_tween()
	_tween.tween_interval(0.4)
	_tween.tween_property(report, "visible_characters", report.text.length(), report.text.length() * CHAR_SECONDS)
	_tween.finished.connect(_finish_typing)


func _build_report() -> String:
	var lines: PackedStringArray = [
		"Night %d complete" % GameManager.night,
		"",
	]
	var tonight := 0.0
	if GameManager.stored_meat.is_empty():
		lines.append("No loot tonight.")
		lines.append("")
	else:
		for index in GameManager.stored_meat.size():
			var batch := GameManager.stored_meat[index]
			tonight += batch.earnings()
			var kind := "Monster" if batch.is_monster() else "Meat"
			lines.append("%s %d: Freshness %.0f%% | Quality %d | $%.2f" % [
				kind, index + 1, batch.freshness * 100.0, batch.quality, batch.earnings(),
			])
		lines.append("")
	lines.append("Tonight: $%.2f" % tonight)
	lines.append("Total: $%.2f" % GameManager.total_money)
	return "\n".join(lines)


func _input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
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
		_on_upgrade_pressed()


func _finish_typing() -> void:
	if _done:
		return
	_done = true
	if _tween != null and _tween.is_running():
		_tween.kill()
	report.visible_characters = report.text.length()
	button.text = "GO TO UPGRADES [Space]"
	button.visible = true
	button.modulate.a = 0.0
	button.grab_focus()
	var appear := create_tween()
	appear.tween_property(button, "modulate:a", 1.0, 0.2)


func _on_upgrade_pressed() -> void:
	if button.disabled:
		return
	button.disabled = true
	$UI_Click.post_event()
	SceneManager.change_scene(UPGRADE_SCENE)


func _process(_delta: float) -> void:
	var count := report.visible_characters
	if count <= _last_count:
		return
	var text := report.text
	var typed := false
	var coin := false
	var total := false
	for i in range(_last_count, count):
		var letter := text[i]
		if letter == "$":
			_in_money = true
		var next := text[i + 1] if i + 1 < text.length() else "\n"
		if _in_money and next == "\n":
			coin = true
			_in_money = false
			if i == text.length() - 1:
				total = true
		if letter != " " and letter != "\n":
			typed = true
	if typed:
		$UI_Typing.post_event()
	if total:
		$Cash_Register.post_event()
	elif coin:
		$Coin.post_event()
	_last_count = count

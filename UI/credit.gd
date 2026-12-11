extends Control

const TITLE_SCENE := "res://UI/start_screen.tscn"
const CREDIT_FONT_SIZE := 24
const CREDIT_COLOR := Color(0.96, 0.94, 0.88)

## Role on the left, name on the right. Empty role = continuation line under the previous credit.
const CREDIT_ROWS: Array[Array] = [
	["Producer:", "Beckett Van Stralen"],
	["Game Design:", "Graham Hamilton"],
	["Additional Game Design:", "Ena K"],
	["", "Paul Li"],
	["", "Beckett Van Stralen"],
	["Game Concept:", "Ena K"],
	["Level Design:", "Valentina Cortes Castellar"],
	["", "Graham Hamilton"],
	["Programmers:", "Paul Li"],
	["", "Ena K"],
	["Artist:", "Valentina Cortes Castellar"],
	["Sound Design & Composition:", "Jesse Shin"],
	["Writers:", "Beckett Van Stralen"],
	["", "Ena K"],
	["Marketing:", "Ena K"],
	["Studio Logo Design:", "Graham Hamilton"],
	["", "Beckett Van Stralen"],
]

@onready var button: Button = $Button
@onready var credits_grid: GridContainer = $Margin/VBox/CreditsWrap/CreditsGrid


func _ready() -> void:
	_build_credits()


func _build_credits() -> void:
	for child in credits_grid.get_children():
		child.queue_free()
	for row in CREDIT_ROWS:
		_add_credit_label(str(row[0]))
		_add_credit_label(str(row[1]))


func _add_credit_label(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", CREDIT_FONT_SIZE)
	label.add_theme_color_override("font_color", CREDIT_COLOR)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	credits_grid.add_child(label)


func _on_button_pressed() -> void:
	button.disabled = true
	$UI_Click.post_event()
	await get_tree().create_timer(0.2).timeout
	await get_tree().process_frame
	SceneManager.change_scene(TITLE_SCENE)

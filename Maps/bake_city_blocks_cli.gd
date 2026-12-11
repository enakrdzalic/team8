extends SceneTree

## Headless entry: godot --headless --path . -s res://Maps/bake_city_blocks_cli.gd

func _initialize() -> void:
	var baker = load("res://Maps/bake_city_blocks_lib.gd").new()
	var code: int = baker.run()
	quit(code)

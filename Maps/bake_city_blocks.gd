@tool
extends EditorScript

## Bake Maps/city_blocks.bin from a red/white collision mask.
##
## How to run in the editor:
##   1. Put your mask at res://Maps/collision_mask.png
##   2. Open this script
##   3. File → Run (Ctrl/Cmd+Shift+X)
##
## Or from terminal:
##   /Applications/Godot.app/Contents/MacOS/Godot --headless --path . -s res://Maps/bake_city_blocks_cli.gd

func _run() -> void:
	var baker = load("res://Maps/bake_city_blocks_lib.gd").new()
	baker.run()
	var editor := get_editor_interface()
	if editor != null:
		editor.get_resource_filesystem().scan()

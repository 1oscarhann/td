extends SceneTree
## Writes CONTROLS.md from the game's real InputMap (Controls.markdown()).
## Run: godot --headless --path . -s res://tools/write_controls.gd

func _initialize() -> void:
	# (GameState adds the default keys at start-up: wait a frame for autoloads.)
	await process_frame
	var f := FileAccess.open("res://CONTROLS.md", FileAccess.WRITE)
	f.store_string(Controls.markdown())
	f.close()
	print(Controls.markdown())
	quit()

extends SceneTree
func _initialize() -> void:
	var th = load("res://scenes/tape/tape_thing.gd").new()
	var t0 := Time.get_ticks_usec()
	var tex: ImageTexture = th._face_texture()
	var t1 := Time.get_ticks_usec()
	print("face texture %d x %d in %.0f ms" % [tex.get_width(), tex.get_height(), (t1 - t0) / 1000.0])
	tex.get_image().save_png("/tmp/claude-0/-home-user-td/513ff981-c553-5835-9f67-e61e03936676/scratchpad/face_tex.png")
	th.free()
	quit()

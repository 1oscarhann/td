extends SceneTree
## THE TAPE: bakes the game's own creature drawings into flat PNGs for the
## tape's 3D billboards (Sprite3D, Doom style). The creatures are drawn in code
## (their _paint), so this poses the real ones in the real level and paints
## them, lit pass, onto a transparent canvas:
##   art/tape/thing_tall.png    the Wedged Thing standing in a tall room (Z2-4)
##   art/tape/thing_low.png     the same, folded into a low gap (Z2-3's crouch)
##   art/tape/arm.png           a Ceiling Arm, all the way out of its vent
##   art/tape/figure.png        the CCTV man, facing you (grey, no face)
## Run it with rendering (xvfb):
##   xvfb-run -a $GODOT --path . -s res://tools/bake_tape_sprites.gd
var main; var level; var player; var gs

func _initialize() -> void:
	gs = root.get_node("GameState")
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main); current_scene = main
	player = main.get_node("Player"); level = main.get_node("Level")
	for i in 10: await physics_frame
	gs.player_caught.disconnect(main._on_player_caught)
	level.act0._cut_started = true; level.act0.power_on = false
	gs.set_zone(2)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://art/tape"))
	var thing: WedgedThing = level.thing
	thing.puppet = true
	# Standing, full height, in the hub (Z2-4).
	var z24: Dictionary = _sec("Z2-4")
	var at := Vector2((float(z24.x0) + 15.5) * 16.0, (float(z24.floor) + 1) * 16.0)
	player.global_position = at + Vector2(-260, 0); player.snap_camera()
	await _pose_thing(thing, at)
	await _capture(func(ci): thing._paint(ci, false), Vector2i(72, 112), Vector2(36, 110), "res://art/tape/thing_tall.png")
	# Folded down into a low gap (Z2-3's crouch, under the low ceiling).
	var z23: Dictionary = _sec("Z2-3")
	var low := Vector2((float(z23.x0) + 14.5) * 16.0, (float(z23.floor) + 1) * 16.0)
	player.global_position = low + Vector2(-260, 0); player.snap_camera()
	await _pose_thing(thing, low)
	await _capture(func(ci): thing._paint(ci, false), Vector2i(96, 64), Vector2(48, 62), "res://art/tape/thing_low.png")
	thing.relocate(Vector2(100, 100), false)
	# A Ceiling Arm, reaching all the way down.
	var arm: CeilingArm = null
	for c in level.creatures.get_children():
		if c is CeilingArm and not c.from_floor:
			arm = c
			break
	if arm != null:
		player.global_position = arm.global_position + Vector2(-30, 60); player.snap_camera()
		arm.set("harmless", true)
		for i in 400:
			if arm.state != CeilingArm.State.REACH:
				arm._enter(CeilingArm.State.REACH)
			await physics_frame
			if arm.length >= arm.max_length * 0.95 and i > 60:
				break
		arm.set_physics_process(false)
		await physics_frame
		await _capture(func(ci): arm._paint(ci), Vector2i(64, 112), Vector2(32, 4), "res://art/tape/arm.png")
		print("arm length %.0f of %.0f, state %d" % [arm.length, arm.max_length, arm.state])
	# The CCTV man, facing you.
	var fig := CCTVFigure.new()
	fig._pose = "front"
	await _capture(func(ci): _paint_figure(ci), Vector2i(24, 48), Vector2(12, 47), "res://art/tape/figure.png")
	fig.free()
	print("BAKE DONE")
	quit(0)


func _sec(id: String) -> Dictionary:
	for s: Dictionary in level.SECTIONS:
		if s.id == id:
			return s
	return {}


func _pose_thing(thing: WedgedThing, at: Vector2) -> void:
	thing.set_physics_process(true)
	thing.relocate(at, true, 0.01)
	for i in 6: await physics_frame
	thing._enter(WedgedThing.State.PATROL)
	thing.speed_override = 0.001
	for i in 120:
		thing.global_position.x = at.x
		thing.target_x = at.x
		await physics_frame
	thing.set_physics_process(false)
	await physics_frame


## The CCTV man's own drawing (CCTVFigure._draw, front pose) onto `ci`.
func _paint_figure(ci: CanvasItem) -> void:
	var f := CCTVFigure.new()
	f._pose = "front"
	var c := Color8(87, 109, 109)
	ci.draw_rect(Rect2(-4, -44, 8, 9), c)
	ci.draw_rect(Rect2(-8, -34, 16, 16), c)
	ci.draw_rect(Rect2(-10, -33, 2, 16), c)
	ci.draw_rect(Rect2(8, -33, 2, 16), c)
	ci.draw_rect(Rect2(-6, -18, 5, 18), c)
	ci.draw_rect(Rect2(1, -18, 5, 18), c)
	f.free()


func _capture(paint: Callable, size: Vector2i, origin: Vector2, path: String) -> void:
	var vp := SubViewport.new()
	vp.size = size
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var proxy := Node2D.new()
	proxy.position = origin
	proxy.draw.connect(func(): paint.call(proxy))
	vp.add_child(proxy)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(path))
	print("baked %s %s" % [path, img.get_used_rect()])
	vp.queue_free()
	await process_frame

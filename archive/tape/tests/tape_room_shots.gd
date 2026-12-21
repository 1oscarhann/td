extends SceneTree
## THE TAPE in the 2D game (SHOT_DIR=...): the side room with the camcorder's
## little screen glowing; the hub door to it; right after the tape (nothing
## behind you, torch on); the REC light; the creak; F3 on the camcorder; the
## dead prop after a reload.
var out_dir := OS.get_environment("SHOT_DIR")
var main; var player; var level; var gs; var ss; var thing; var cam
func frames(n: int) -> void:
	for i in n: await process_frame
func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("shot ", name, "  ", cam.debug_line().replace("\n", " "))
## A 4x close-up of the shelf (the camcorder), from the frame just saved.
func detail(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	var p: Vector2 = cam.get_global_transform_with_canvas().origin
	var r := Rect2i(int(p.x) - 40, int(p.y) - 62, 80, 45).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	var c := img.get_region(r)
	c.resize(c.get_width() * 4, c.get_height() * 4, Image.INTERPOLATE_NEAREST)
	c.save_png("%s/%s.png" % [out_dir, name])
	print("shot ", name)
func put_thing_away() -> void:
	thing.reset()
	thing.stalking = false; gs.thing_stalking = false
	thing.relocate(Vector2(100, 100), false)
func _initialize() -> void:
	await process_frame
	gs = root.get_node("GameState"); ss = root.get_node("SaveStates")
	ss.delete_save()
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main); current_scene = main
	player = main.get_node("Player"); level = main.get_node("Level")
	await frames(10)
	gs.player_caught.disconnect(main._on_player_caught)
	main.get_node("UI/Fade").color.a = 0.0
	level.voice.set_process(false)
	thing = level.thing; cam = level.camcorder
	gs.set_zone(2)
	get_nodes_in_group("thing_lesson")[0]._finish()
	put_thing_away()
	player.torch.set_available(true)
	await frames(200)                      # (let the opening line type out and fade)
	# The hub: the old door left ajar.
	var hub_door = level.back_door("z24_z27")
	player.global_position = hub_door.global_position + Vector2(-70, 0); player.facing = 1
	await frames(30); player.snap_camera(); player.torch.set_on(true, false); player.torch.force_aim(Vector2(1, -0.15).normalized())
	await frames(20)
	await shot("2d_01_the_hub_door_ajar")
	# The room, dark: the screen glowing on the shelf.
	player.global_position = cam.global_position + Vector2(-120, 0); player.facing = 1
	player.torch.set_on(false, false)
	await frames(30); player.snap_camera(); await frames(20)
	await shot("2d_02_the_room_dark_the_screen_glowing")
	detail("2d_02b_close_up_the_screen_glowing")
	player.global_position = cam.global_position + Vector2(-24, 0)
	player.torch.set_on(true, false); player.torch.force_aim(Vector2(1, -0.2).normalized())
	await frames(30); player.snap_camera(); await frames(20)
	await shot("2d_03_at_the_shelf")
	# Play it, cut it short (the footage is rendered elsewhere), the aftermath.
	cam.interact_hold(player, 0.1)
	await frames(20)
	await shot("2d_04_press_play_the_tape_full_screen")
	cam.view().stop(true)
	player.facing = -1
	player.torch.force_aim(Vector2(-1, -0.1).normalized())
	await frames(12)
	await shot("2d_05_after_nothing_behind_you")
	var e := 0.0
	while not cam.rec_on and e < 4.0:
		await process_frame; e += 1.0 / 30.0
	player.global_position = cam.global_position + Vector2(-64, 0); player.facing = 1
	player.torch.set_on(false, false)
	await frames(4)
	while fmod(cam._t, 1.0) > 0.25:        # (on the blink)
		await process_frame
	await shot("2d_06_rec_light_on_by_itself")
	detail("2d_06b_close_up_rec_light")
	while cam.after_step != "creak" and e < 8.0:
		await process_frame; e += 1.0 / 30.0
	player.facing = -1; player.torch.set_on(true, false); player.torch.force_aim(Vector2(-1, -0.1).normalized())
	await frames(40)
	await shot("2d_07_the_door_creaks")
	var f3 := InputEventKey.new(); f3.keycode = KEY_F3; f3.pressed = true
	main._unhandled_input(f3)
	await frames(6)
	await shot("2d_08_f3")
	print("SHOTS DONE")
	quit(0)

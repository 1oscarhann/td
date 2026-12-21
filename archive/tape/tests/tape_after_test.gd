extends SceneTree
## THE TAPE's aftermath, fair? Hiding in the Z2-7 cupboard, N times.
## A player who hides ~1 s after the creak and holds their breath only while
## it's within earshot (the bot's rule). How close does it get, for how long,
## and does it catch you? Run with --fixed-fps 30. RUNS=n, TRACE=1.
var main; var player; var level; var gs; var ss; var thing; var cam; var caught := 0
func frames(n: int) -> void:
	for i in n: await process_frame
func sec_of(pos: Vector2) -> String:
	return str(level.section_at(pos).get("id", "?"))
func put_thing_away() -> void:
	thing.reset()
	thing.stalking = false; gs.thing_stalking = false
	thing.relocate(Vector2(100, 100), false)

func _initialize() -> void:
	ss = root.get_node("SaveStates")
	gs = root.get_node("GameState")
	await process_frame
	ss.delete_save()
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main); current_scene = main
	player = main.get_node("Player"); level = main.get_node("Level")
	await frames(10)
	gs.player_caught.disconnect(main._on_player_caught)
	gs.player_caught.connect(func(_b): caught += 1)
	thing = level.thing
	cam = level.camcorder
	gs.set_zone(2)
	player.torch.set_available(true); player.torch.set_on(false, false)
	get_nodes_in_group("thing_lesson")[0]._finish()
	var cupboard = null
	for sp in get_nodes_in_group("hiding_spots"):
		if sec_of(sp.global_position) == "Z2-7": cupboard = sp
	var runs := int(OS.get_environment("RUNS")) if OS.get_environment("RUNS") != "" else 12
	var tot_caught := 0
	var all_left := true
	var worst := 0.0
	for r in runs:
		seed(1000 + r * 77)
		if player.is_hidden: player.leave_hiding(true)
		put_thing_away()
		main._dying = false
		cam.watched = false; cam.after_t = -1.0; cam.after_step = ""; cam.rec_on = false
		caught = 0
		player.global_position = cam.global_position + Vector2(-12, 0); player.velocity = Vector2.ZERO; player.facing = 1
		player.snap_camera()
		await frames(4)
		cam.interact_hold(player, 0.1)
		await frames(90)
		var esc := InputEventAction.new(); esc.action = "pause"; esc.pressed = true
		Input.parse_input_event(esc)
		await frames(2)
		var esc_up := InputEventAction.new(); esc_up.action = "pause"; esc_up.pressed = false
		Input.parse_input_event(esc_up)
		var e := 0.0
		var creak_at := -1.0
		var hid := false
		var close_t := 0.0; var close_run := 0.0; var close_max := 0.0
		var min_d := 9999.0
		var left_at := -1.0
		var held_max := 0.0
		var trace := []
		var states := {}
		while e < 45.0 and caught == 0:
			await process_frame; e += 1.0 / 30.0
			if creak_at < 0.0 and cam.after_step == "creak": creak_at = e
			if creak_at > 0.0 and e > creak_at + 1.0 and not hid:
				player.global_position = cupboard.global_position; player.hide_in(cupboard); hid = true
			var d := absf(thing.global_position.x - cupboard.global_position.x)
			var here: bool = thing.visible and sec_of(thing.global_position) == "Z2-7"
			if here:
				min_d = minf(min_d, d)
				states[thing.state] = true
			if hid and here and left_at < 0.0:
				pass
			if hid and left_at < 0.0 and creak_at > 0.0 and e > creak_at + 6.0 and not here and thing.following_door() == null:
				left_at = e
			var r_h: float = lerpf(8.0, 36.0, gs.tension)
			var in_ear: bool = here and d < r_h + 10.0
			if in_ear:
				close_t += 1.0 / 30.0; close_run += 1.0 / 30.0; close_max = maxf(close_max, close_run)
			else:
				close_run = 0.0
			if hid and in_ear and player.breath_held < 3.6 and player._gasp_cd <= 0.0: Input.action_press("run")
			else: Input.action_release("run")
			held_max = maxf(held_max, player.breath_held)
			if OS.get_environment("TRACE") != "" and int(e * 30.0) % 15 == 0 and creak_at > 0.0:
				trace.append("%.1f st%d d%d%s t%.2f b%.1f" % [e, thing.state, int(d), "" if here else "(out)", gs.tension, player.breath_held])
			if left_at > 0.0 and e > left_at + 2.0:
				break
		Input.action_release("run")
		tot_caught += caught
		if left_at < 0.0: all_left = false
		worst = maxf(worst, close_max)
		print("RUN %d: caught %d  closest %d px  within earshot %.1f s total, %.1f s longest stretch  breath used max %.1f  left the room at %s  states %s  tension %.2f" % [r, caught, int(min_d),
				close_t, close_max, held_max, ("%.1f s" % (left_at - creak_at)) if left_at > 0 else "never", str(states.keys()), gs.tension])
		if not trace.is_empty() and (caught > 0 or OS.get_environment("TRACE") == "all"):
			print("   " + " | ".join(trace))
	var ok := tot_caught == 0 and all_left and worst < 3.6
	print(("PASS " if ok else "FAIL ") + "hidden in the cupboard after the tape, holding your breath only while it's in earshot: never caught, it always leaves  caught %d of %d, left every time %s, longest in earshot %.1f s (a held breath lasts 4)" % [tot_caught, runs, all_left, worst])
	print("TAPE_AFTER_TEST " + ("PASS" if ok else "FAIL"))
	quit(0)

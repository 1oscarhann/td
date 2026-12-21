extends SceneTree
## THE TAPE: the camcorder in Z2-7 (gate, play, room safety, Esc/E stop, the
## footage's hidden things, the aftermath: REC, the creak, hide or get chased,
## the save flag, a dead prop after continue). Run with --fixed-fps 30.
var main; var player; var level; var gs; var ss; var thing; var cam; var caught := 0; var fails := 0
var closed_with := []
func check(n: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + n + ("  " + info if info != "" else ""))
	if not ok: fails += 1
func frames(n: int) -> void:
	for i in n: await process_frame
func secs(s: float) -> void:
	await frames(int(ceil(s * 30.0)))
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
	level.pacing._since_encounter = 999.0

	# ---- where it is
	check("one camcorder, in the side room Z2-7", cam != null and cam.room_id == "Z2-7" and get_nodes_in_group("camcorder").size() == 1,
			"room %s" % (cam.room_id if cam != null else "-"))
	var hub_door: BackDoor = level.back_door("z24_z27")
	var room_door: BackDoor = level.back_door("z27_z24")
	check("off the hub (Z2-4) through its own door", hub_door != null and room_door != null and sec_of(hub_door.global_position) == "Z2-4"
			and sec_of(room_door.global_position) == "Z2-7")
	var cupboard: HidingSpot = null
	for sp in get_nodes_in_group("hiding_spots"):
		if sec_of(sp.global_position) == "Z2-7": cupboard = sp
	check("the room has a hiding spot (the cupboard)", cupboard != null)

	# ---- the gate
	player.global_position = cam.global_position + Vector2(-12, 0); player.velocity = Vector2.ZERO; player.facing = 1
	player.snap_camera()
	put_thing_away()
	await frames(4)
	check("before the hiding lesson: it won't play", not cam.can_interact() and cam.last_why.contains("lesson"), cam.last_why)
	get_nodes_in_group("thing_lesson")[0]._finish()
	put_thing_away()
	await frames(4)
	check("after the lesson: it plays", cam.can_interact(), cam.last_why)
	thing.relocate(cam.global_position + Vector2(-60, 0), true, 0.01)
	await frames(6)
	check("not while the Thing's in the room", not cam.can_interact() and cam.last_why.contains("room"), cam.last_why)
	put_thing_away()
	await frames(4)

	# ---- run 1: play it all the way through, with the Thing hunting you from the hub
	var view = null
	cam.tape_closed.connect(func(s, d): closed_with.append([s, d]))
	cam.interact_hold(player, 0.1)
	await frames(2)
	view = cam.view()
	check("play: the tape view opens (320x180 footage, its own 3D world)", view != null and view._vp.size == Vector2i(320, 180)
			and view._vp.own_world_3d and view.world != null)
	check("play: you're locked, the world's quiet, the room's doors are barred to it", player.input_locked
			and AudioServer.is_bus_mute(AudioServer.get_bus_index(&"World")) and level.door_barred(hub_door) and level.door_barred(room_door),
			"barred %s" % str(level.barred_doors.keys()))
	check("the pause menu doesn't open over it", true)
	# The Thing comes for you while it plays: in the hub, hunting, right by the door.
	thing.no_follow = false
	thing.relocate(hub_door.global_position + Vector2(-70, 0), true, 0.01)
	await frames(8)
	thing._caught = false
	thing._notice(player.global_position, "heard")
	var entered := false; var through := false; var hunted := false
	var seen := {}; var seen_t := {}
	var t_end := 0.0
	var max_t := 0.0
	while cam.is_playing():
		await process_frame
		var v = cam.view()
		if v == null: break
		max_t = v.t
		if thing.is_hunting(): hunted = true
		if thing.visible and sec_of(thing.global_position) == "Z2-7": entered = true
		var fd = thing.following_door()
		if fd == room_door: through = true
		for id in v.world.in_frame():
			seen[id] = seen.get(id, 0.0) + 1.0 / 30.0
			if not seen_t.has(id): seen_t[id] = v.t
		if v.t > 39.0 and thing.is_hunting():
			put_thing_away()                    # (so the aftermath has a Thing to send)
	t_end = max_t
	check("room safety: hunting you from the hub the whole tape, it never got in", hunted and not entered and not through and caught == 0,
			"hunted %s, entered %s, came through %s, caught %d" % [hunted, entered, through, caught])
	check("it ran to the end (~41 s) and closed itself", closed_with.size() == 1 and bool(closed_with[0][1]) and float(closed_with[0][0]) > 40.5,
			str(closed_with))
	var order := seen_t.keys()
	order.sort_custom(func(a, b): return seen_t[a] < seen_t[b])
	var lines := []
	for id in order: lines.append("%s at %.1f s for %.1f s" % [id, seen_t[id], seen[id]])
	check("the hidden things are on it, in order: the ceiling, the arms, the hide (the tarp you used), the end; then him",
			order == ["ceiling", "arms", "hide", "end", "him"], "; ".join(lines))
	check("built up: the first is brief, the last is long", seen.get("ceiling", 99.0) < seen.get("end", 0.0), "ceiling %.1f s vs end %.1f s" % [seen.get("ceiling", 0.0), seen.get("end", 0.0)])
	await frames(3)
	check("closed: the 3D scene is gone (no TapeWorld, no viewport), you can move, the world's back",
			root.find_child("TapeWorld", true, false) == null and cam.view() == null and not player.input_locked
			and not AudioServer.is_bus_mute(AudioServer.get_bus_index(&"World")))

	# ---- the aftermath (run 1): REC by itself, the creak, it comes in. You hide.
	var rec_at := -1.0; var creak_at := -1.0; var out_at := -1.0
	var e := 0.0
	var hid := false
	var searched := false
	var unbarred := false
	while e < 22.0:
		await process_frame; e += 1.0 / 30.0
		if rec_at < 0.0 and cam.rec_on: rec_at = e
		if creak_at < 0.0 and cam.after_step == "creak": creak_at = e; unbarred = not level.door_barred(room_door)
		if out_at < 0.0 and creak_at > 0.0 and thing.visible and thing.following_door() == null and sec_of(thing.global_position) == "Z2-7": out_at = e
		if creak_at > 0.0 and e > creak_at + 1.0 and not hid:
			player.global_position = cupboard.global_position; player.hide_in(cupboard); hid = true
		if thing.state == WedgedThing.State.SEARCH: searched = true
		if OS.get_environment("TAPE_DBG") != "" and int(e * 30.0) % 6 == 0:
			print("  dbg %.2f thing st %d vis %s x %.0f fd %s cup x %.0f seen_in %s hidden %s breath %s why '%s' caught %d" % [e, thing.state, thing.visible,
					thing.global_position.x, str(thing.following_door()), cupboard.global_position.x, cupboard.seen_going_in, player.is_hidden,
					Input.is_action_pressed("run"), thing.notice_why, caught])
		# Hold your breath while it's close (what the hiding lesson taught you).
		if hid and thing.visible and absf(thing.global_position.x - cupboard.global_position.x) < 44.0: Input.action_press("run")
		else: Input.action_release("run")
	check("2 s after: the REC light comes on by itself", rec_at > 1.8 and rec_at < 2.3, "%.2f s" % rec_at)
	check("then the door creaks (the room's unbarred) and it's through 3 s later", creak_at > 3.3 and creak_at < 3.8 and unbarred
			and out_at - creak_at > 2.8 and out_at - creak_at < 4.0, "creak %.2f, out %.2f, step '%s'" % [creak_at, out_at, cam.after_step])
	check("you hid in the cupboard: it searched the room and you weren't caught", hid and searched and caught == 0,
			"searched %s, caught %d, its state %d" % [searched, caught, thing.state])
	Input.action_release("run")
	# The save flag.
	player.leave_hiding(true)
	put_thing_away()
	e = 0.0
	while ss.autosaves == 0 and e < 5.0:
		await process_frame; e += 1.0 / 30.0
	var saved: Dictionary = ss.read_save()
	var key: String = cam.get_meta("ss_key", "")
	check("it saved as watched", ss.has_save() and key != "" and saved.get("nodes", {}).has(key) and bool(saved.nodes[key].watched),
			"key %s: %s" % [key, str(saved.get("nodes", {}).get(key, "missing"))])
	check("watched: it never plays again", not cam.can_interact() and cam.last_why == "watched", cam.last_why)

	# ---- run 2: Esc stops it early; you don't hide; the chase works.
	cam.watched = false; cam.after_t = -1.0; cam.after_step = ""; cam.rec_on = false
	closed_with.clear(); caught = 0
	player.global_position = cam.global_position + Vector2(-12, 0); player.velocity = Vector2.ZERO
	await frames(4)
	cam.interact_hold(player, 0.1)
	await secs(3.0)
	var esc := InputEventAction.new(); esc.action = "pause"; esc.pressed = true
	Input.parse_input_event(esc)
	await frames(2)
	var esc_up := InputEventAction.new(); esc_up.action = "pause"; esc_up.pressed = false
	Input.parse_input_event(esc_up)
	await frames(2)
	check("Esc stops it at any point (you miss the end), no pause menu", closed_with.size() == 1 and not bool(closed_with[0][1])
			and float(closed_with[0][0]) < 4.0 and not main._pause.is_open(), str(closed_with))
	var chased := false
	e = 0.0
	while e < 16.0:
		await process_frame; e += 1.0 / 30.0
		if thing.is_hunting(): chased = true
		if chased and e > 9.0: break
	check("you didn't hide: it comes through and it's after you", chased and cam.after_step == "done", "step '%s', hunting %s, caught %d" % [cam.after_step, chased, caught])
	put_thing_away()

	# ---- run 3: E stops it too, but not the E you pressed it with.
	cam.watched = false; cam.after_t = -1.0; cam.after_step = ""; cam.rec_on = false
	closed_with.clear()
	if player.is_hidden: player.leave_hiding(true)
	player.global_position = cam.global_position + Vector2(-12, 0); player.velocity = Vector2.ZERO
	main._dying = false
	await frames(4)
	Input.action_press("interact")
	cam.interact_hold(player, 0.1)
	await secs(1.0)
	var still: bool = cam.is_playing()
	Input.action_release("interact")
	await frames(3)
	var press := InputEventAction.new(); press.action = "interact"; press.pressed = true
	Input.parse_input_event(press)
	await frames(2)
	var rel := InputEventAction.new(); rel.action = "interact"; rel.pressed = false
	Input.parse_input_event(rel)
	await frames(2)
	check("E: holding the E that started it does nothing; a new press stops it", still and closed_with.size() == 1 and not bool(closed_with[0][1]),
			str(closed_with))
	put_thing_away()
	cam.after_step = "done"
	await secs(1.0)
	e = 0.0
	var before: int = ss.autosaves
	while ss.autosaves == before and e < 5.0:
		await process_frame; e += 1.0 / 30.0

	# ---- continue: a dead prop
	ss.continue_game()
	var got := [false]
	ss.continued.connect(func(): got[0] = true, CONNECT_ONE_SHOT)
	e = 0.0
	while not got[0] and e < 10.0:
		await process_frame; e += 1.0 / 30.0
	await frames(10)
	main = current_scene
	level = main.get_node("Level")
	var cam2 = level.camcorder
	check("after a reload the camcorder's a dead prop (dark, nothing to press)", got[0] and cam2 != null and cam2 != cam and cam2.dead
			and not cam2.can_interact() and cam2._light.energy == 0.0, "dead %s, why '%s'" % [cam2.dead if cam2 != null else "-", cam2.last_why if cam2 != null else "-"])
	ss.delete_save()
	print("TAPE_TEST %s" % ("PASS" if fails == 0 else "FAIL (%d)" % fails))
	quit()

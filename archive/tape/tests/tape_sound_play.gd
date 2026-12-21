extends SceneTree
var fails := 0
func check(n, ok, d = ""):
	print(("PASS " if ok else "FAIL ") + n + ("  " + str(d) if d != "" else ""))
	if not ok: fails += 1
func _initialize() -> void:
	await process_frame
	await process_frame
	var AD = root.get_node("AudioDirector")
	var v = load("res://scenes/tape/tape_view.gd").new()
	v.context = {"now": 1765000000.0}
	var closed := []
	v.closed.connect(func(s, c): closed.append([s, c]))
	root.add_child(v)
	v.start()
	var tape := AudioServer.get_bus_index(&"Tape")
	var s = v.sound
	var silent_bad := 0; var silent_frames := 0; var max_voices := 0; var held_bad := []
	var states := {}
	var full := []
	var fired_before := 0
	while v.is_open():
		await process_frame
		if not is_instance_valid(v) or not v.is_open(): break
		var t: float = v.t
		var main := 0
		for k in 24:
			if s._voices[k].playing: main += 1
		if main >= 24 and full.size() < 12: full.append("%.2f" % t)
		max_voices = maxi(max_voices, main)
		states[s.breath_state(t)] = true
		if (t >= 43.05 and t < 44.45) or t > 46.05:
			silent_frames += 1
			if not AudioServer.is_bus_mute(tape) or s.playing_voices() > 0: silent_bad += 1
	check("played to the end and closed", closed.size() == 1 and bool(closed[0][1]), str(closed))
	check("dead silence 43-44.5 and on the blue: tape bus muted, no voices", silent_frames > 40 and silent_bad == 0, "%d/%d bad" % [silent_bad, silent_frames])
	check("his and its sounds never run out of voices (24)", max_voices < 24, "%d at %s" % [max_voices, str(full)])
	check("every breath state happens", states.keys().size() >= 9, str(states.keys()))
	await process_frame
	var m = AD.tape_thing_muffle()
	check("closed: tape bus unmuted, at 0 dB, the Thing's filter put back", not AudioServer.is_bus_mute(tape)
			and is_equal_approx(AudioServer.get_bus_volume_db(tape), 0.0) and is_equal_approx(m.x, 1900.0), str(m))
	# held: no breath cue but a leak or a catch while he's backing away / looking back
	var bad := []
	var v2 = load("res://scenes/tape/tape_view.gd").new()
	v2.manual = true
	v2.context = {"now": 1765000000.0}
	root.add_child(v2)
	v2.start()
	for c in v2.sound.cues:
		var name := str(c[1])
		if name in ["tape_nerv_in", "tape_nerv_out", "tape_pant_in", "tape_pant_out", "tape_gasp", "tape_release", "tape_strain", "tape_winded"]:
			if v2.sound.breath_held(float(c[0])): bad.append("%.2f %s" % [c[0], name])
	check("held while backing away and looking back: only leaks and catches", bad.is_empty(), str(bad))
	var words := 0
	for c in v2.sound.cues:
		if str(c[1]) in ["call", "scream", "wail_distant", "notice"]: words += 1
	check("no screams", words == 0)
	var steps := 0
	for c in v2.sound.cues:
		if str(c[1]) in ["tape_run_step", "tape_walk_step"]: steps += 1
	check("a step for every stride (%d)" % steps, steps > 50)
	# a seek never fires a backlog
	v2.sound.start()
	v2.sound.update(10.0)
	var f0: int = v2.sound.fired
	v2.sound.update(35.0)
	check("a seek fires nothing", v2.sound.fired == f0, "%d -> %d" % [f0, v2.sound.fired])
	v2.stop(false)
	await process_frame
	print("FAILS %d" % fails)
	quit(fails)

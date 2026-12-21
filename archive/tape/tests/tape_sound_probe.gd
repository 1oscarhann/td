extends SceneTree
func _initialize() -> void:
	await process_frame
	await process_frame
	var v = load("res://scenes/tape/tape_view.gd").new()
	v.manual = true
	v.context = {"now": 1765000000.0}
	root.add_child(v)
	var t0 := Time.get_ticks_msec()
	v.start()
	print("start ms ", Time.get_ticks_msec() - t0)
	var s = v.sound
	var counts := {}
	for c in s.cues:
		counts[c[1]] = counts.get(c[1], 0) + 1
	print("cues ", s.cues.size(), " ", counts)
	print("run steps ", s.run_steps.size())
	var missing := {}
	for c in s.cues:
		if root.get_node("AudioDirector").get_variant(str(c[1]), int(c[2])) == null: missing[c[1]] = true
	print("missing ", missing.keys())
	var taps := []
	for c in s.cues:
		if c[1] == "tape_limb" and float(c[0]) > 24.0 and float(c[0]) < 26.0: taps.append("%.2f:%.0f" % [c[0], c[3]])
	print("limbs 24-26 ", taps)
	var late := []
	for c in s.cues:
		if float(c[0]) > 41.0: late.append("%.2f %s %.0f" % [c[0], c[1], c[3]])
	print("late ", late)
	for t in [5.0, 16.0, 25.0, 30.5, 39.0, 43.5, 45.0]:
		v.seek(t)
		print(v.debug_line())
	v.stop(false)
	await process_frame
	quit(0)

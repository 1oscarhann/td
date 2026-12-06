extends SceneTree
## THE TAPE: renders frames of the footage (the real view: VHS shader, OSD,
## timestamp) at chosen times, without playing the game. Screenshots for the
## report, and a quick way to look at a change.
##   xvfb-run -a $GODOT --path . -s res://tools/render_tape.gd -- [out_dir] [spot_sec] [facing] [crouched] [times...]
## Defaults: ../screenshots/tape, Z2-4, 1, 0, the named shots below.
## Writes <name>.png (640x360, what you see) and raw/<name>.png (the 320x180
## footage before the tape).

const SHOTS := [
	["01_play_start", 0.9],
	["02_stairs_down", 1.6],
	["03_hidden1_ceiling_thing", 7.5],
	["04_fuse_box", 10.3],
	["05_ladder", 16.6],
	["06_cut_glitch", 17.05],
	["07_radio", 18.0],
	["08_hidden3_arms_over_the_door", 24.8],
	["09_hidden2_figure_in_the_tarp", 26.4],
	["10_hidden4_end_of_the_corridor", 30.8],
	["11_into_the_room", 34.6],
	["12_him_from_behind", 38.9],
	["13_blue", 40.4],
]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := ProjectSettings.globalize_path("res://").path_join("../screenshots/tape")
	var spot := "Z2-4"
	var facing := 1
	var crouched := false
	var shots: Array = SHOTS.duplicate()
	if args.size() >= 1:
		out = args[0]
	if args.size() >= 2:
		spot = args[1]
	if args.size() >= 3:
		facing = int(args[2])
	if args.size() >= 4:
		crouched = args[3] == "1"
	if args.size() >= 5:
		shots = []
		for i in range(4, args.size()):
			shots.append(["t%05.2f" % float(args[i]), float(args[i])])
	DirAccess.make_dir_recursive_absolute(out.path_join("raw"))
	var v = load("res://scenes/tape/tape_view.gd").new()
	v.manual = true
	v.context = {"now": Time.get_unix_time_from_system(), "spot_sec": spot, "spot": "", "facing": facing,
			"crouched": crouched, "trail": {}}
	root.add_child(v)
	v.start()
	# The hide figure moves with the spot you used: find where it's on tape.
	if args.size() < 5 and (facing != 1 or crouched) and spot == "Z2-4":
		shots = [["11_into_the_room", 34.6], ["12_him_from_behind", 38.9]]
	elif args.size() < 5 and spot != "Z2-4":
		var lo := -1.0; var hi := -1.0
		var at := 0.0
		while at < v.world.length:
			v.seek(at)
			await process_frame                     # (the camera's frustum updates on the frame)
			if v.world.in_frame().has("hide"):
				if lo < 0.0: lo = at
				hi = at
			at += 0.05
		shots = [["09_hidden2_figure_in_your_spot_%s" % spot, (lo + hi) * 0.5], ["12_him_from_behind", 38.9]]
		print("hide figure (%s) on tape %.2f-%.2f s" % [spot, lo, hi])
	for s in shots:
		v.seek(float(s[1]))
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(str(s[0]) + ".png"))
		v._vp.get_texture().get_image().save_png(out.path_join("raw").path_join(str(s[0]) + ".png"))
		print("%s  %s" % [s[0], v.debug_line()])
	v.stop(false)
	await process_frame
	print("RENDER DONE")
	quit(0)

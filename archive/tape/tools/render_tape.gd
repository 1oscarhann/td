extends SceneTree
## THE TAPE: renders frames of the footage (the real view: VHS shader, OSD,
## timestamp) at chosen times, without playing the game. Screenshots for the
## report, and a quick way to look at a change.
##   xvfb-run -a $GODOT --path . -s res://tools/render_tape.gd -- [out_dir] [times...]
## Defaults: ../screenshots/tape and the named shots below.
## Writes <name>.png (640x360, what you see) and raw/<name>.png (the 320x180
## footage before the tape).

const SHOTS := [
	["01_play_start", 0.9],
	["02_nervous_walk_torch_hand_checks_the_corner", 6.9],
	["03_look_back_over_the_shoulder", 9.6],
	["04_taps_ahead_wedged_and_still", 13.6],
	["05_backing_away", 16.6],
	["06_it_moves", 18.9],
	["07_running_his_legs", 21.6],
	["08_look_back_1", 23.8],
	["09_look_back_2", 27.5],
	["10_the_door_slammed", 30.1],
	["11_the_door_burst", 31.0],
	["12_look_back_3", 35.0],
	["13_he_trips", 38.2],
	["14_camera_on_its_side_his_hand", 39.4],
	["15_his_hand_dragged_out", 40.8],
	["16_its_limbs_plant_past_the_lens", 42.6],
	["17_silence", 43.4],
	["18_the_torch_dies_its_eyes", 44.4],
	["19_the_head_in_the_lens_a_flash", 45.35],
	["20_blue", 46.4],
]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out := ProjectSettings.globalize_path("res://").path_join("../screenshots/tape")
	var shots: Array = SHOTS.duplicate()
	if args.size() >= 1:
		out = args[0]
	if args.size() >= 2:
		shots = []
		for i in range(1, args.size()):
			shots.append(["t%05.2f" % float(args[i]), float(args[i])])
	DirAccess.make_dir_recursive_absolute(out.path_join("raw"))
	var v = load("res://scenes/tape/tape_view.gd").new()
	v.manual = true
	v.context = {"now": Time.get_unix_time_from_system()}
	root.add_child(v)
	v.start()
	# (A warm-up: the very first frame comes out without its light.)
	v.seek(float(shots[0][1]))
	for i in 6:
		await process_frame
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

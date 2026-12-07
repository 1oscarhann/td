extends SceneTree
## THE TAPE: a look at the Thing on its own (art checks). Poses the footage
## at tape time t, then moves the camera (the torch on top of it) to look at
## its head or body from a distance and angle, through the same VHS view. The
## filmer is hidden.
##   xvfb-run -a $GODOT --path . -s res://tools/render_thing.gd -- <out_dir> <t:target:dist:yaw:pitch> ...
## target: head | chest | hand ; yaw/pitch in degrees around the target
## (yaw 0 = from straight in front of its face / from up the corridor ahead).

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	DirAccess.make_dir_recursive_absolute(out.path_join("raw"))
	var v = load("res://scenes/tape/tape_view.gd").new()
	v.manual = true
	v.context = {"now": Time.get_unix_time_from_system()}
	root.add_child(v)
	v.start()
	var w = v.world
	v.seek(15.0)
	for i in 6:
		await process_frame
	for i in range(1, args.size()):
		var p: PackedStringArray = args[i].split(":")
		var t := float(p[0])
		var target := p[1]
		var dist := float(p[2])
		var yaw := deg_to_rad(float(p[3]))
		var pitch := deg_to_rad(float(p[4]))
		v.seek(t)
		w.filmer.visible = false
		var th = w.thing
		var at: Vector3
		var fwd: Vector3                      # the way "in front" is
		var sk: Skeleton3D = th.skel
		if target == "head":
			at = th.eye_pos
			var hb: Transform3D = sk.global_transform * sk.get_bone_global_pose(TapeThing.B_HEAD)
			fwd = -hb.basis.z
		elif target == "hand":
			var hb: Transform3D = sk.global_transform * sk.get_bone_global_pose(TapeThing.B_LIMB0 + 2)
			at = hb.origin
			fwd = (w.cam.global_position - at).normalized()
		else:
			var cb: Transform3D = sk.global_transform * sk.get_bone_global_pose(TapeThing.B_CHEST)
			at = cb.origin + Vector3.DOWN * 0.3
			fwd = cb.basis.y
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
		var dir := fwd.rotated(Vector3.UP, yaw)
		dir = (dir * cos(pitch) + Vector3.UP * sin(pitch)).normalized()
		var eye := at + dir * dist
		var cx := Transform3D(Basis.looking_at(at - eye, Vector3.UP), eye)
		w.cam.global_transform = cx
		w.torch.global_transform = Transform3D(cx.basis, eye + cx.basis * Vector3(0.12, -0.08, 0.05))
		w.light.light_energy = w.LIGHT_E
		for f in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var nm := "%s_%s_%.1f_%d_%d" % [p[0], target, dist, int(p[3]), int(p[4])]
		root.get_texture().get_image().save_png(out.path_join(nm + ".png"))
		v._vp.get_texture().get_image().save_png(out.path_join("raw").path_join(nm + ".png"))
		print(nm, "  jaw %.2f  verts %d" % [th.jaw_open(t), th.vertex_count()])
	v.stop(false)
	quit()

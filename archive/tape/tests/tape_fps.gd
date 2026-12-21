extends SceneTree
## THE TAPE: frame rate with and without the tape playing, the hitch when it
## loads, and that it frees itself (objects, nodes, video memory). The real
## game, windowed, vsync off. Run without --fixed-fps:
##   xvfb-run -a $G --path . -s res://_smoketest/tape_fps.gd --resolution 1280x720
var main; var player; var level; var gs; var ss; var thing; var cam

func put_thing_away() -> void:
	thing.reset()
	thing.stalking = false; gs.thing_stalking = false
	thing.relocate(Vector2(100, 100), false)

func snap() -> Dictionary:
	return {"objects": Performance.get_monitor(Performance.OBJECT_COUNT),
			"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			"vram_mb": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
			"tex_mb": Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
			"static_mb": Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0}

func measure(label: String, secs: float, stop_when_closed := false) -> Dictionary:
	var times := []
	var last := Time.get_ticks_usec()
	var start := last
	var draws := 0.0; var prims := 0.0; var n := 0
	while float(Time.get_ticks_usec() - start) / 1e6 < secs:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append(float(now - last) / 1000.0)
		last = now
		draws += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		prims += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		n += 1
		if stop_when_closed and cam.view() == null:
			break
	var total := float(last - start) / 1000.0
	var sorted := times.duplicate(); sorted.sort()
	var r := {"label": label, "frames": times.size(), "fps": times.size() / (total / 1000.0),
			"p50": sorted[int(sorted.size() * 0.5)], "p95": sorted[int(sorted.size() * 0.95)],
			"p99": sorted[int(sorted.size() * 0.99)], "worst": sorted[-1], "draws": draws / maxf(1, n), "prims": prims / maxf(1, n)}
	print("FPS %-22s %5.1f fps over %4d frames  frame ms: median %.1f  p95 %.1f  p99 %.1f  worst %.1f  draw calls %.0f  primitives %.0f" % [
			label, r.fps, r.frames, r.p50, r.p95, r.p99, r.worst, r.draws, r.prims])
	return r

func _initialize() -> void:
	ss = root.get_node("SaveStates")
	gs = root.get_node("GameState")
	await process_frame
	ss.delete_save()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main); current_scene = main
	player = main.get_node("Player"); level = main.get_node("Level")
	for i in 20: await process_frame
	gs.player_caught.disconnect(main._on_player_caught)
	thing = level.thing
	cam = level.camcorder
	gs.set_zone(2)
	get_nodes_in_group("thing_lesson")[0]._finish()
	put_thing_away()
	player.torch.set_available(true); player.torch.set_on(true, false)
	player.global_position = cam.global_position + Vector2(-12, 0); player.velocity = Vector2.ZERO; player.facing = 1
	player.snap_camera()
	for i in 60: await process_frame
	print("RENDERER %s  adapter %s  %s  window %s" % [RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name(),
			RenderingServer.get_video_adapter_vendor(), str(DisplayServer.window_get_size())])
	await measure("the room, no tape", 8.0)
	var before := snap()
	# The frame it loads in (the 3D scene's built then).
	var t0 := Time.get_ticks_usec()
	cam.interact_hold(player, 0.1)
	var t1 := Time.get_ticks_usec()
	await process_frame
	var t2 := Time.get_ticks_usec()
	await process_frame
	var t3 := Time.get_ticks_usec()
	var during := snap()
	print("LOAD build (load the script, make the 3D scene): %.0f ms; first frame (shaders compile): %.0f ms; second frame %.0f ms" % [
			(t1 - t0) / 1000.0, (t2 - t1) / 1000.0, (t3 - t2) / 1000.0])
	await measure("the tape playing", 60.0, true)
	cam.after_step = "skipped: measuring"           # (no Thing through the door while we measure)
	put_thing_away()
	for i in 90: await process_frame
	var after := snap()
	await measure("the room, after", 8.0)
	print("MEM before: %s" % str(before))
	print("MEM playing: %s" % str(during))
	print("MEM after: %s" % str(after))
	var freed: bool = root.find_child("TapeWorld", true, false) == null and cam.view() == null \
			and absf(after.nodes - before.nodes) < 40
	print("FREED %s (nodes %d -> %d -> %d)" % [freed, before.nodes, during.nodes, after.nodes])
	# Again (warm caches): how much of the hitch was compiling shaders?
	cam.watched = false; cam.after_t = -1.0; cam.after_step = ""; cam.rec_on = false; cam.dead = false
	player.global_position = cam.global_position + Vector2(-12, 0)
	for i in 10: await process_frame
	t0 = Time.get_ticks_usec()
	cam.interact_hold(player, 0.1)
	t1 = Time.get_ticks_usec()
	await process_frame
	t2 = Time.get_ticks_usec()
	print("LOAD again: build %.0f ms; first frame %.0f ms" % [(t1 - t0) / 1000.0, (t2 - t1) / 1000.0])
	if cam.view() != null: cam.view().stop(false)
	print("FPS DONE")
	quit(0)

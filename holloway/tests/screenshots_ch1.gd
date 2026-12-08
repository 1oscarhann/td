extends Node
## Dev helper: plays Chapter 1's second half (Phase 2 cutscenes) and saves
## screenshots to $HOLLOWAY_SHOTS. Needs a real or virtual display:
##   HOLLOWAY_SHOTS=/tmp/shots xvfb-run godot --path . --fixed-fps 60 res://tests/screenshots_ch1.tscn

var _dir := ""
var _last_line := ""


func _ready() -> void:
	if self == get_tree().current_scene:
		var runner := Node.new()
		runner.set_script(get_script())
		runner.process_mode = Node.PROCESS_MODE_ALWAYS
		get_tree().root.add_child.call_deferred(runner)
		return
	_dir = OS.get_environment("HOLLOWAY_SHOTS")
	CaptionManager.line_started.connect(func(_id: String, text: String) -> void: _last_line = text)
	_run.call_deferred()


func _run() -> void:
	for slot in SaveManager.SLOTS:
		SaveManager.delete_save(slot)
	Game.new_game()
	await _until(func() -> bool: return ChapterManager.current_objective_id == "check_street", 60.0)
	var world: Node = get_tree().current_scene
	var player: Player = world.player
	player._invuln_timer = 99999.0
	# Skip straight to the promise.
	world.teleport_player(Vector2(256, 640))
	await _until(func() -> bool: return ChapterManager.current_objective_id == "back_to_jamie", 60.0)
	world.teleport_player(Vector2(150, 230))
	await _until(func() -> bool: return _last_line.begins_with("Promise."), 60.0)
	await _until(func() -> bool: return ChapterManager.has_flag("ch1_time_skip"), 30.0)
	await _wait(1.0)
	await _shot("08_time_skip")
	await _until(func() -> bool: return _last_line.begins_with("You said"), 30.0)
	await _wait(0.6)
	await _shot("09_jamie_wakes")
	await _until(func() -> bool: return _last_line.begins_with("Jamie, WAIT"), 30.0)
	await _wait(0.5)
	await _shot("10_jamie_runs")
	await _until(func() -> bool: return ChapterManager.current_objective_id == "find_jamie", 30.0)
	await _wait(5.0)
	world.teleport_player(Vector2(256, 540))
	await _until(func() -> bool: return _last_line.begins_with("GET IT OFF"), 40.0)
	await _wait(0.3)
	await _shot("11_ambush")
	await _until(func() -> bool: return ChapterManager.current_objective_id == "kill_ambusher", 20.0)
	await _wait(0.5)
	await _shot("12_get_it_off_him")
	var ambusher := world.actors.get_node_or_null("Ambusher") as Zombie
	for i in 30:
		if ambusher == null or ambusher.dead:
			break
		if player.global_position.distance_to(ambusher.global_position) > 18.0:
			world.teleport_player(ambusher.global_position + Vector2(-14, 0))
		player.facing = player.global_position.direction_to(ambusher.global_position)
		player._start_attack()
		await _wait(0.5)
	await _until(func() -> bool: return _last_line.begins_with("Yeah. It's nothing"), 40.0)
	await _wait(2.5)
	await _shot("13_truck_arrives")
	await _until(func() -> bool: return _last_line.begins_with("Left arm"), 40.0)
	await _wait(0.8)
	await _shot("14_holloway")
	await _until(func() -> bool: return ScreenFX.greyscale > 0.5, 60.0)
	await _wait(0.12)
	await _shot("15_the_shot")
	await _wait(1.5)
	await _shot("16_after_the_shot")
	await _until(func() -> bool: return _last_line.begins_with("Curfew"), 30.0)
	await _wait(1.0)
	await _shot("17_curfew")
	await _until(func() -> bool: return ChapterManager.current_index == 1, 60.0)
	await _wait(2.0)
	await _shot("18_chapter_two_card")
	await _until(func() -> bool: return ChapterManager.current_objective_id == "explore", 60.0)
	await _wait(0.5)
	await _shot("19_chapter_two")
	world.play_cutscene("res://cutscenes/test_snap.tscn")
	await _wait(2.45)
	await _shot("20_snap_flash")
	await _wait(2.8)
	await _shot("21_snap_grey")
	for slot in SaveManager.SLOTS:
		SaveManager.delete_save(slot)
	get_tree().quit()


func _until(condition: Callable, timeout_sec: float) -> void:
	for i in int(timeout_sec * 60.0):
		if condition.call():
			return
		await get_tree().process_frame
	print("TIMEOUT waiting (%.0fs)" % timeout_sec)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(_dir.path_join(shot_name + ".png"))
	print("saved ", shot_name)

extends Node
## Dev helper: plays the opening and saves screenshots to the folder given
## by the HOLLOWAY_SHOTS environment variable. Needs a real (or virtual) display.

var _dir := ""


func _ready() -> void:
	if self == get_tree().current_scene:
		var runner := Node.new()
		runner.set_script(get_script())
		runner.process_mode = Node.PROCESS_MODE_ALWAYS
		get_tree().root.add_child.call_deferred(runner)
		return
	_dir = OS.get_environment("HOLLOWAY_SHOTS")
	_run.call_deferred()


func _run() -> void:
	for slot in SaveManager.SLOTS:
		SaveManager.delete_save(slot)
	Game.new_game()
	await _wait(3.0)
	await _shot("01_title_card")
	await _wait(5.5)
	await _shot("02_flat_start")
	await _wait(3.0)
	await _shot("03_intro_caption")
	var world: Node = get_tree().current_scene
	world.teleport_player(Vector2(250, 395))
	await _wait(0.6)
	await _shot("04_hallway_candle")
	world.teleport_player(Vector2(260, 560))
	await _wait(0.8)
	await _shot("05_street_door")
	world.teleport_player(Vector2(400, 690))
	await _wait(0.8)
	await _shot("06_street_east")
	Game.debug_enabled = true
	Game.debug_toggled.emit(true)
	world.player.make_noise(world.player.sprint_noise)
	await _wait(0.15)
	await _shot("07_debug_overlay")
	for slot in SaveManager.SLOTS:
		SaveManager.delete_save(slot)
	get_tree().quit()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(_dir.path_join(shot_name + ".png"))
	print("saved ", shot_name)

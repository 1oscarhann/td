extends Node
## Automated smoke test (Phase 1 systems + the Phase 2 Chapter 1 story). Plays the slice with simulated input and
## checks each system. Run headless (fast, fixed timestep):
##   godot --headless --path . --fixed-fps 60 res://tests/smoke_test.tscn
## Exit code 0 = all passed. WARNING: deletes your saves in user://saves/.

var _failures := 0


func _ready() -> void:
	# Scene changes free the current scene, so hand the test over to a copy
	# that lives directly under the root and survives them.
	if self == get_tree().current_scene:
		var runner := Node.new()
		runner.set_script(get_script())
		runner.name = "SmokeRunner"
		runner.process_mode = Node.PROCESS_MODE_ALWAYS
		get_tree().root.add_child.call_deferred(runner)
		return
	_run.call_deferred()


func _run() -> void:
	for slot in SaveManager.SLOTS:
		SaveManager.delete_save(slot)

	_log("--- New game / title card")
	Game.new_game()
	await _frames(40)
	_check(get_tree().current_scene.name == "World", "world scene loaded")
	_check(Game.is_input_locked(), "input locked during title card")
	await _until(func() -> bool: return SaveManager.read_save("autosave").size() > 0, 15.0)
	_check(SaveManager.read_save("autosave").size() > 0, "autosave written at chapter start")

	_log("--- Intro captions")
	await _until(func() -> bool: return ChapterManager.current_objective_id == "check_street", 60.0)
	_check(ChapterManager.current_objective_id == "check_street", "intro finished -> objective check_street")
	_check(not Game.is_input_locked(), "input unlocked after intro")

	var world: Node = get_tree().current_scene
	var player: Player = world.player
	var map := player.get_world_2d().navigation_map

	_log("--- Navigation & collision")
	await _frames(5)
	var path := NavigationServer2D.map_get_path(map, Vector2(256, 640), Vector2(152, 200), true)
	_check(path.size() > 1 and path[-1].distance_to(Vector2(152, 200)) < 12.0,
		"nav path from street into living room (%d points)" % path.size())
	var path_blocked := NavigationServer2D.map_get_path(map, Vector2(150, 150), Vector2(150, 50), true)
	_check(path_blocked.is_empty() or path_blocked[-1].distance_to(Vector2(150, 50)) > 30.0, "no nav path into the void above the flat")

	_log("--- Walk out of the flat (real movement + chunk streaming)")
	# Around the TV, through the living-room door, along the hall, out the front door.
	for p in [Vector2(88, 270), Vector2(112, 270), Vector2(112, 400), Vector2(256, 400), Vector2(256, 640)]:
		await _walk_to(player, p, 8.0)
		print("    reached %v" % player.global_position.round())
	_check(player.global_position.distance_to(Vector2(256, 640)) < 20.0, "walked from the sofa to the street")
	_check(world.streamer.loaded_chunks().size() >= 2, "flat + street chunks loaded")
	var zombies := get_tree().get_nodes_in_group("zombies")
	_check(zombies.size() == 3, "3 zombies spawned in the street (got %d)" % zombies.size())

	_log("--- Street beat: loudhailer noise + rename")
	await _frames(3)
	var investigating := 0
	for z in zombies:
		print("    %s at %v: %s" % [z.spawn_id, z.global_position.round(), z.fsm.current_name()])
		if z.fsm.current_name() in [&"Investigate", &"Chase", &"Attack", &"Search"]:
			investigating += 1
	_check(investigating > 0, "loudhailer noise alerted zombies (%d)" % investigating)
	# Test-only god mode while the captions play, or the street eats us.
	player._invuln_timer = 9999.0
	await _until(func() -> bool: return ChapterManager.current_objective_id == "back_to_jamie", 40.0)
	_check(ChapterManager.current_objective_id == "back_to_jamie", "objective -> back_to_jamie")
	_check(CaptionManager.get_speaker("cordon_voice")["name"] == "CORDON LOUDHAILER", "speaker renamed mid-conversation")

	player._invuln_timer = 0.0

	_log("--- Zombie sees, chases and attacks")
	var z: Zombie = zombies[0]
	world.teleport_player(z.global_position + Vector2(40, 0))
	z.facing = Vector2.RIGHT
	await _until(func() -> bool: return player.health < player.max_health, 10.0)
	_check(player.health < player.max_health, "zombie hurt the player (hp %d)" % player.health)

	_log("--- Melee kills a zombie")
	player.heal(100)
	var target_id := z.spawn_id
	for i in 12:
		if z.dead:
			break
		player.facing = player.global_position.direction_to(z.global_position)
		player._start_attack()
		await _frames(30)
	_check(z.dead, "zombie killed by melee")
	_check(Game.get_object_state(target_id, "dead", false) == true, "death recorded in world state")

	_log("--- Manual save + load")
	world.teleport_player(Vector2(60, 430))  # next to the save spot, far from zombies
	await _frames(240)
	var saved_pos := player.global_position
	_check(SaveManager.save_game(SaveManager.MANUAL), "manual save")
	print("    dead at save: %s" % [Game.world_state.keys()])
	CaptionManager.set_speaker_name("cordon_voice", "SHOULD BE REVERTED")
	SaveManager.load_game(SaveManager.MANUAL)
	await _until_new_world(world.get_instance_id(), 10.0)
	await _frames(60)
	world = get_tree().current_scene
	player = world.player
	_check(player.global_position.distance_to(saved_pos) < 2.0, "player position restored")
	_check(ChapterManager.current_objective_id == "back_to_jamie", "objective restored (got %s)" % ChapterManager.current_objective_id)
	_check(CaptionManager.get_speaker("cordon_voice")["name"] == "CORDON LOUDHAILER", "speaker name restored")
	world.teleport_player(Vector2(256, 600))
	await _frames(10)
	var ids := []
	for zz in get_tree().get_nodes_in_group("zombies"):
		ids.append(zz.spawn_id)
	_check(not target_id in ids, "dead zombie did not respawn (alive: %s)" % [ids])

	_log("--- Back to Jamie -> the promise -> time skip")
	_check(not ChapterManager.is_area_unlocked("outskirts"), "outskirts locked in chapter 1")
	world.teleport_player(Vector2(150, 230))
	await _until(func() -> bool: return ChapterManager.has_flag("ch1_time_skip"), 60.0)
	_check(ChapterManager.has_flag("ch1_time_skip"), "promise -> time skip")
	var street_alive := 0
	for zz in get_tree().get_nodes_in_group("zombies"):
		if not zz.is_queued_for_deletion() and str(zz.spawn_id).begins_with("chunk_0_1/"):
			street_alive += 1
	_check(street_alive == 0, "street cleared overnight (%d left)" % street_alive)
	_check(SaveManager.read_save("autosave")["chapter"]["flags"].has("ch1_time_skip"), "checkpoint saved at the time skip")

	_log("--- Cutscene: Jamie wakes you and runs")
	await _until(func() -> bool: return world.is_cutscene_playing(), 20.0)
	_check(world.is_cutscene_playing(), "jamie-runs cutscene started")
	_check(Game.is_input_locked() and Game.cinematic, "cutscene locks input + cinematic mode")
	_check(not world.get_node("HUD").visible, "HUD hidden during cutscene")
	await _frames(60)
	_check(ScreenFX.letterbox > 0.9, "letterbox bars in")
	await _until(func() -> bool: return ChapterManager.current_objective_id == "find_jamie", 60.0)
	_check(ChapterManager.current_objective_id == "find_jamie", "objective -> find_jamie")
	_check(not Game.is_input_locked() and not Game.cinematic, "control handed back after cutscene")
	var jamie: Npc = _actor("jamie")
	await _until(func() -> bool: return not jamie.is_walking(), 15.0)
	print("    jamie at %v" % jamie.global_position.round())
	_check(jamie.global_position.distance_to(Vector2(296, 600)) < 6.0, "Jamie ran out to the street")
	_check(Game.get_object_state("jamie", "position") != null, "Jamie's position remembered")

	_log("--- Cutscene: the ambush")
	world.teleport_player(Vector2(256, 540))
	await _until(func() -> bool: return ChapterManager.current_objective_id == "kill_ambusher", 40.0)
	_check(ChapterManager.current_objective_id == "kill_ambusher", "objective -> kill_ambusher")
	_check(SaveManager.read_save("autosave")["chapter"]["objective"] == "find_jamie", "checkpoint saved before the ambush")
	var ambusher := world.actors.get_node_or_null("Ambusher") as Zombie
	_check(ambusher != null and not ambusher.frozen, "ambusher released after the cutscene")
	if ambusher:
		print("    ambusher state: %s" % ambusher.fsm.current_name())
	_check(jamie.pose == "down", "Jamie is down")

	_log("--- Dying in the ambush reloads the checkpoint at the door")
	var ambush_world := world.get_instance_id()
	player._invuln_timer = 0.0
	player.take_damage(1000, player.global_position + Vector2.RIGHT)
	await _until_new_world(ambush_world, 20.0)
	world = get_tree().current_scene
	player = world.player
	_check(ChapterManager.current_index == 0 and ChapterManager.has_flag("ch1_jamie_ran"), "reloaded mid-chapter, not from the start")
	await _until(func() -> bool: return ChapterManager.current_objective_id == "kill_ambusher", 40.0)
	_check(ChapterManager.current_objective_id == "kill_ambusher", "ambush replayed after reload")
	jamie = _actor("jamie")
	ambusher = world.actors.get_node_or_null("Ambusher") as Zombie
	_check(ambusher != null and jamie != null, "fresh ambusher + Jamie after reload")
	player._invuln_timer = 9999.0
	for i in 20:
		if ambusher == null or ambusher.dead:
			break
		if player.global_position.distance_to(ambusher.global_position) > 18.0:
			world.teleport_player(ambusher.global_position + Vector2(-14, 0))
		player.facing = player.global_position.direction_to(ambusher.global_position)
		player._start_attack()
		await _frames(30)
	_check(ambusher != null and ambusher.dead, "ambusher killed")
	player._invuln_timer = 0.0

	_log("--- Cutscene: Holloway")
	await _until(func() -> bool: return ScreenFX.greyscale > 0.5, 120.0)
	_check(ScreenFX.greyscale > 0.5, "the shot: colour drained")
	await _frames(10)  # the drop takes a few frames to bottom out
	_check(Audio.get_bus_db(&"World") < -20.0, "the shot: world audio dropped (%.1f dB)" % Audio.get_bus_db(&"World"))
	_check(jamie.pose == "dead", "Jamie is dead")
	_check(Game.get_object_state("jamie", "pose") == "dead", "Jamie's death remembered")
	_check(CaptionManager.get_speaker("holloway")["name"] == "HOLLOWAY", "Holloway named mid-conversation")

	_log("--- Chapter 2")
	await _until(func() -> bool: return ChapterManager.current_index == 1, 90.0)
	_check(ChapterManager.current_index == 1, "rolled into chapter 2")
	_check(Game.is_input_locked(), "title card up")
	_check(ScreenFX.greyscale == 0.0 and Audio.get_bus_db(&"World") == 0.0, "screen + audio reset for chapter 2")
	_check(ChapterManager.is_area_unlocked("outskirts"), "chapter 2 unlocked the outskirts")
	await _until(func() -> bool: return ChapterManager.current_objective_id == "explore", 60.0)
	_check(ChapterManager.current_objective_id == "explore", "chapter 2 intro -> objective explore")
	_check(is_instance_valid(jamie) and jamie.pose == "dead", "Jamie's body still in the street")
	_check(int(SaveManager.read_save("autosave")["chapter"]["index"]) == 1, "autosave at chapter 2 start")
	_check(not Game.is_input_locked() and not Game.cinematic and world.get_node("HUD").visible, "control back in chapter 2")

	_log("--- Debug cutscene (Ch7 snap effect)")
	world.play_cutscene("res://cutscenes/test_snap.tscn")
	await _until(func() -> bool: return ScreenFX.greyscale > 0.9, 20.0)
	_check(ScreenFX.greyscale > 0.9, "snap: colour drained to grey")
	_check(Audio.get_bus_db(&"World") < -30.0, "snap: world audio gone")
	await _until(func() -> bool: return not world.is_cutscene_playing(), 30.0)
	await _frames(90)  # the restore tweens take 1s
	_check(ScreenFX.greyscale < 0.01 and absf(Audio.get_bus_db(&"World")) < 0.5, "snap: everything restored after")
	_check(not Game.is_input_locked() and not Game.cinematic, "snap: control back")

	_log("--- Death reloads the latest save")
	player.take_damage(1000, player.global_position + Vector2.RIGHT)
	_check(player.is_dead, "player died")
	var dead_world_id := world.get_instance_id()
	await _until_new_world(dead_world_id, 15.0)
	await _frames(30)
	_check(get_tree().current_scene.get_instance_id() != dead_world_id, "world reloaded after death")
	_check(not get_tree().current_scene.player.is_dead, "player alive after reload")
	_check(ChapterManager.current_index == 1, "reloaded into chapter 2")
	var reloaded_jamie: Npc = _actor("jamie")
	_check(reloaded_jamie != null and reloaded_jamie.pose == "dead", "Jamie still dead after reload")

	_log("=== %s (%d failures)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	for slot in SaveManager.SLOTS:
		SaveManager.delete_save(slot)
	get_tree().quit(1 if _failures > 0 else 0)


# --- helpers ----------------------------------------------------------------

func _actor(actor_id: String) -> Node:
	for node in get_tree().get_nodes_in_group("actors"):
		if node.get("actor_id") == actor_id:
			return node
	return null


func _walk_to(player: Player, point: Vector2, tolerance: float) -> void:
	var dirs := {"move_left": Vector2.LEFT, "move_right": Vector2.RIGHT, "move_up": Vector2.UP, "move_down": Vector2.DOWN}
	for i in 60 * 20:
		var to := point - player.global_position
		if to.length() < tolerance:
			break
		var d := to.normalized()
		for action in dirs:
			var strength := maxf(d.dot(dirs[action]), 0.0)
			if strength > 0.05:
				Input.action_press(action, strength)
			else:
				Input.action_release(action)
		await get_tree().physics_frame
	for action in dirs:
		Input.action_release(action)


func _until(condition: Callable, timeout_sec: float) -> void:
	var frames := int(timeout_sec * 60.0)
	for i in frames:
		if condition.call():
			return
		await get_tree().process_frame


## Waits until a different World instance than old_id is the current scene.
func _until_new_world(old_id: int, timeout_sec: float) -> void:
	await _until(func() -> bool:
		var scene := get_tree().current_scene
		return scene != null and scene.get_instance_id() != old_id and scene.name == "World", timeout_sec)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
	print(("  ok   " if ok else "  FAIL ") + what)


func _log(text: String) -> void:
	print(text)

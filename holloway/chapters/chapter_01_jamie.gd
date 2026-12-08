extends ChapterScript
## Chapter 1 - JAMIE.
##   intro (flat) -> check the street (loudhailer) -> back to Jamie, the promise
##   -> time skip -> Jamie wakes you and runs out (cutscene) -> go after him
##   -> the ambush (cutscene) -> kill it -> Holloway (cutscene) -> Chapter 2.
## Every beat is resumable from a save: begin() works out where we were from
## the flags and the current objective.

const LOUDHAILER_POS := Vector2(500, 650)  # east end of the street
const JAMIE_WAKE := Vector2(112, 170)      # next to the sofa
const JAMIE_STREET := Vector2(296, 600)    # where Jamie stops in the road
## The Cordon swept the street during the night: these never come back.
const STREET_ZOMBIES := ["chunk_0_1/Z1", "chunk_0_1/Z2", "chunk_0_1/Z3"]

const CUTSCENE_JAMIE_RUNS := "res://cutscenes/ch1_jamie_runs.tscn"
const CUTSCENE_SCRATCH := "res://cutscenes/ch1_scratch.tscn"
const CUTSCENE_HOLLOWAY := "res://cutscenes/ch1_holloway.tscn"


func begin() -> void:
	ChapterManager.story_trigger.connect(_on_trigger)
	if not flag("ch1_intro_done"):
		await _intro()
		return
	# Resuming from a save: furthest beat first.
	var objective := ChapterManager.current_objective_id
	if flag("ch1_jamie_dead"):
		_end_chapter()
	elif flag("ch1_ambusher_dead"):
		_holloway()
	elif objective == "kill_ambusher":
		_scratch()  # the ambusher itself isn't saved: replay the ambush
	elif flag("ch1_jamie_ran"):
		_put_jamie_in_street()  # objective find_jamie is restored; the trigger does the rest
	elif flag("ch1_time_skip"):
		_jamie_runs()
	elif flag("objective_done:back_to_jamie"):
		_time_skip()
	elif flag("objective_done:check_street") and objective == "":
		ChapterManager.set_objective("back_to_jamie")


func _intro() -> void:
	Game.lock_input("ch1_intro")
	await wait(0.8)
	var finished: bool = await CaptionManager.play_and_wait("chapter_01/intro")
	Game.unlock_input("ch1_intro")
	if not finished:
		return
	set_flag("ch1_intro_done")
	ChapterManager.set_objective("check_street")


func _on_trigger(trigger_id: String) -> void:
	var objective := ChapterManager.current_objective_id
	match trigger_id:
		"ch1_reached_street":
			if objective == "check_street":
				_street_beat()
		"ch1_back_with_jamie":
			if objective == "back_to_jamie":
				_promise_beat()
		"ch1_found_jamie":
			if objective == "find_jamie":
				_scratch()


func _street_beat() -> void:
	ChapterManager.complete_objective("check_street")
	# The loudhailer is LOUD: every zombie in the street turns toward it.
	NoiseBus.emit(get_tree(), LOUDHAILER_POS, 450.0)
	if not await CaptionManager.play_and_wait("chapter_01/street"):
		return
	ChapterManager.set_objective("back_to_jamie")


func _promise_beat() -> void:
	ChapterManager.complete_objective("back_to_jamie")
	Game.lock_input("ch1_promise")
	var finished: bool = await CaptionManager.play_and_wait("chapter_01/back_with_jamie")
	Game.unlock_input("ch1_promise")
	if finished:
		await _time_skip()


## Fade out on the promise, fade in hours later.
func _time_skip() -> void:
	Game.lock_input("ch1_skip")
	await Game.fade_out(1.5)
	Game.set_fade_message("Before dawn.")
	for id in STREET_ZOMBIES:
		Game.set_object_state(id, "dead", true)
	for zombie in get_tree().get_nodes_in_group("zombies"):
		if zombie.spawn_id in STREET_ZOMBIES:
			zombie.queue_free()
	world().teleport_player(world().spawns.get_node("ch1_start").global_position)
	player().heal(player().max_health)
	var jamie := find_actor("jamie")
	if jamie:
		jamie.place_at(JAMIE_WAKE)
		jamie.set_talk_enabled(false)
	set_flag("ch1_time_skip")
	checkpoint()
	await wait(2.5)
	Game.set_fade_message("")
	await Game.fade_in(1.5)
	Game.unlock_input("ch1_skip")
	await _jamie_runs()


func _jamie_runs() -> void:
	if not await play_cutscene(CUTSCENE_JAMIE_RUNS):
		return
	set_flag("ch1_jamie_ran")
	ChapterManager.set_objective("find_jamie")


## Loading a save made while Jamie was still running: put him where he was going.
func _put_jamie_in_street() -> void:
	var jamie := find_actor("jamie")
	if jamie and jamie.global_position.distance_to(JAMIE_STREET) > 4.0:
		jamie.place_at(JAMIE_STREET)
		jamie.set_pose("stand")
		jamie.set_talk_enabled(false)


func _scratch() -> void:
	# Checkpoint while the objective still says "find Jamie": dying in the
	# fight reloads here, at the door, and the trigger replays the ambush.
	ChapterManager.set_objective("find_jamie")
	checkpoint()
	ChapterManager.complete_objective("find_jamie")
	if not await play_cutscene(CUTSCENE_SCRATCH):
		return
	var ambusher := world().actors.get_node_or_null("Ambusher") as Zombie
	if ambusher:
		var target := ObjectiveTarget.new()  # the marker follows the zombie
		target.objective_id = "kill_ambusher"
		ambusher.add_child(target)
		ChapterManager.set_objective("kill_ambusher")
		while is_instance_valid(ambusher) and not ambusher.dead:
			await wait(0.2)
	set_flag("ch1_ambusher_dead")
	await _holloway()


func _holloway() -> void:
	ChapterManager.complete_objective("kill_ambusher")
	Game.lock_input("ch1_holloway")
	await wait(1.5)
	# If the fight dragged you away, cut back to Jamie instead of a long walk.
	var jamie := find_actor("jamie")
	if jamie and player().global_position.distance_to(jamie.global_position) > 110.0:
		await Game.fade_out(0.5)
		world().teleport_player(jamie.global_position + Vector2(-40, -20))
		await wait(0.3)
		await Game.fade_in(0.5)
	Game.unlock_input("ch1_holloway")
	if not await play_cutscene(CUTSCENE_HOLLOWAY):
		return
	set_flag("ch1_jamie_dead")
	await _end_chapter()


## The Holloway cutscene leaves the screen grey and the HUD hidden; we fade
## to black, clean up and roll straight into Chapter 2's title card.
func _end_chapter() -> void:
	Game.lock_input("ch1_end")
	Game.set_cinematic(true)
	await Game.fade_out(3.0)
	ScreenFX.reset()
	Audio.reset()
	await wait(1.5)
	ChapterManager.next_chapter()  # the title card is opaque from its first frame
	Game.set_cinematic(false)
	Game.unlock_input("ch1_end")
	Game.set_black(false)

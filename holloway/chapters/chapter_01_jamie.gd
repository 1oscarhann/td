extends ChapterScript
## Chapter 1 - JAMIE. Phase 1 slice: the flat at night, the street, back to Jamie.
## (Jamie's death scene comes later, once the cutscene system exists.)

const LOUDHAILER_POS := Vector2(500, 650)  # east end of the street


func begin() -> void:
	ChapterManager.story_trigger.connect(_on_trigger)
	if not flag("ch1_intro_done"):
		await _intro()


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
				_jamie_beat()


func _street_beat() -> void:
	ChapterManager.complete_objective("check_street")
	# The loudhailer is LOUD: every zombie in the street turns toward it.
	NoiseBus.emit(get_tree(), LOUDHAILER_POS, 450.0)
	if not await CaptionManager.play_and_wait("chapter_01/street"):
		return
	ChapterManager.set_objective("back_to_jamie")


func _jamie_beat() -> void:
	ChapterManager.complete_objective("back_to_jamie")
	if not await CaptionManager.play_and_wait("chapter_01/back_with_jamie"):
		return
	ChapterManager.set_objective("explore")
	# Area-unlock test: the barricade at the west end of the street opens.
	ChapterManager.unlock_area("outskirts")
	Game.notify("End of Phase 1 slice. West barricade unlocked (area test).")

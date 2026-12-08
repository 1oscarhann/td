extends ChapterScript
## Chapter 2 - ALONE. Placeholder: you wake next to Jamie, say his name and
## Holloway's, and the west barricade opens (the "outskirts" area unlock).


func begin() -> void:
	if flag("ch2_intro_done"):
		return
	Game.lock_input("ch2_intro")
	var p := player()
	var jamie := find_actor("jamie")
	if jamie:
		p.face_direction(p.global_position.direction_to(jamie.global_position))
	var finished: bool = await CaptionManager.play_and_wait("chapter_02/intro")
	Game.unlock_input("ch2_intro")
	if not finished:
		return
	set_flag("ch2_intro_done")
	ChapterManager.set_objective("explore")
	Game.notify("End of Phase 2. West barricade open (area unlock test).")

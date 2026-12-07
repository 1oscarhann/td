extends Node
## Chapter progression (autoload "ChapterManager").
## Owns: chapter data, title cards, objectives, story flags, unlocked areas,
## and the per-chapter story script (a ChapterScript living under the World).

signal chapter_started(index: int)
## Emitted with {} when the objective is cleared.
signal objective_changed(objective: Dictionary)
signal areas_changed
## Fired by TriggerZones and anything else story scripts should react to.
signal story_trigger(trigger_id: String)
## The world listens to this and moves the player to World/Spawns/<spawn_name>.
signal spawn_requested(spawn_name: String)

const CHAPTERS_PATH := "res://data/chapters.json"
const TITLE_CARD := preload("res://ui/title_card.tscn")

var chapters: Array = []
var current_index := 0
var current_objective_id := ""
var flags: Dictionary = {}
var unlocked_areas: Dictionary = {}  # area_id -> true (used as a set)

var _world: Node
var _chapter_script: Node


func _ready() -> void:
	var data: Variant = JsonUtil.read_file(CHAPTERS_PATH, {})
	if data is Dictionary and data.get("chapters") is Array:
		chapters = data["chapters"]
	if chapters.is_empty():
		push_error("No chapters loaded from %s" % CHAPTERS_PATH)


func reset() -> void:
	current_index = 0
	current_objective_id = ""
	flags.clear()
	unlocked_areas.clear()


## The world registers itself so chapter scripts can live (and die) with it.
func attach_world(world: Node) -> void:
	_world = world


func current_chapter() -> Dictionary:
	if current_index >= 0 and current_index < chapters.size():
		return chapters[current_index]
	return {}


# --- Chapter flow -----------------------------------------------------------

## Fresh start of a chapter: title card -> autosave -> story script.
func start_chapter(index: int) -> void:
	current_index = index
	current_objective_id = ""
	var chapter := current_chapter()
	if chapter.is_empty():
		push_error("No chapter at index %d" % index)
		return
	_unlock_areas_up_to(index)
	objective_changed.emit({})

	Game.lock_input("title_card")
	var card := TITLE_CARD.instantiate()
	add_child(card)  # child of this autoload, so it survives anything the world does
	# The card is opaque black from its first frame, so we can move the player now.
	var spawn: String = chapter.get("spawn", "")
	if spawn != "":
		spawn_requested.emit(spawn)
	await card.play(int(chapter.get("number", index + 1)), str(chapter.get("title", "")))
	card.queue_free()
	Game.unlock_input("title_card")

	SaveManager.save_game(SaveManager.AUTOSAVE)
	chapter_started.emit(index)
	_start_chapter_script(chapter)


## After loading a save: no title card; the story script resumes from flags.
func resume_chapter() -> void:
	var chapter := current_chapter()
	if chapter.is_empty():
		return
	objective_changed.emit(get_current_objective())
	areas_changed.emit()
	_start_chapter_script(chapter)


func next_chapter() -> void:
	if current_index + 1 < chapters.size():
		start_chapter(current_index + 1)
	else:
		push_warning("Already on the last chapter.")


func _start_chapter_script(chapter: Dictionary) -> void:
	if is_instance_valid(_chapter_script):
		_chapter_script.queue_free()
	_chapter_script = null
	var path: String = chapter.get("script", "")
	if path == "" or not is_instance_valid(_world):
		return
	if not ResourceLoader.exists(path):
		push_error("Chapter script missing: %s" % path)
		return
	var story_script: GDScript = load(path)
	_chapter_script = story_script.new()
	_chapter_script.name = "ChapterScript"
	_world.add_child(_chapter_script)
	_chapter_script.begin()


# --- Objectives -------------------------------------------------------------

func set_objective(objective_id: String) -> void:
	current_objective_id = objective_id
	objective_changed.emit(get_current_objective())


func complete_objective(objective_id: String) -> void:
	set_flag("objective_done:" + objective_id)
	if current_objective_id == objective_id:
		set_objective("")


## {} if there is no objective. Otherwise the objective's data from chapters.json
## (at least "id" and "text").
func get_current_objective() -> Dictionary:
	if current_objective_id == "":
		return {}
	for objective in current_chapter().get("objectives", []):
		if objective is Dictionary and objective.get("id") == current_objective_id:
			return objective
	return {"id": current_objective_id, "text": current_objective_id}


# --- Flags ------------------------------------------------------------------

func set_flag(flag_name: String, value: Variant = true) -> void:
	flags[flag_name] = value


func get_flag(flag_name: String, fallback: Variant = false) -> Variant:
	return flags.get(flag_name, fallback)


func has_flag(flag_name: String) -> bool:
	return flags.has(flag_name) and bool(flags[flag_name])


# --- Areas ------------------------------------------------------------------

func is_area_unlocked(area_id: String) -> bool:
	return unlocked_areas.has(area_id)


func unlock_area(area_id: String) -> void:
	if not unlocked_areas.has(area_id):
		unlocked_areas[area_id] = true
		areas_changed.emit()


func _unlock_areas_up_to(index: int) -> void:
	for i in range(0, mini(index + 1, chapters.size())):
		for area in chapters[i].get("unlocks", []):
			unlocked_areas[str(area)] = true
	areas_changed.emit()


# --- Triggers ---------------------------------------------------------------

func fire_trigger(trigger_id: String) -> void:
	story_trigger.emit(trigger_id)


# --- Save / load ------------------------------------------------------------

func get_save_data() -> Dictionary:
	return {
		"index": current_index,
		"objective": current_objective_id,
		"flags": flags.duplicate(true),
		"areas": unlocked_areas.keys(),
	}


func load_save_data(data: Dictionary) -> void:
	current_index = int(data.get("index", 0))
	current_objective_id = str(data.get("objective", ""))
	var saved_flags: Variant = data.get("flags", {})
	flags = saved_flags.duplicate(true) if saved_flags is Dictionary else {}
	unlocked_areas.clear()
	var areas: Variant = data.get("areas", [])
	if areas is Array:
		for area in areas:
			unlocked_areas[str(area)] = true

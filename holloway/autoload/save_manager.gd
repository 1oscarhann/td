extends Node
## Saves/loads the game as JSON in user://saves/ (autoload "SaveManager").
##
## Each system hands over its own dictionary (get_save_data / load_save_data),
## so this file never needs to know their internals.
##   autosave - written at the start of every chapter
##   manual   - written at safe spots (and F5 in debug builds)
##
## Where is user://? Editor menu: Project > Open User Data Folder.

signal game_saved(slot: String)
signal game_loaded(slot: String)

const SAVE_DIR := "user://saves/"
const SAVE_VERSION := 1
const AUTOSAVE := "autosave"
const MANUAL := "manual"
const SLOTS := [AUTOSAVE, MANUAL]

## Player data waiting for the world scene to finish loading.
var _pending_player_data: Dictionary = {}


func save_game(slot: String) -> bool:
	var player := get_tree().get_first_node_in_group("player") as Player
	var data := {
		"version": SAVE_VERSION,
		"slot": slot,
		"timestamp": Time.get_unix_time_from_system(),
		"datetime": Time.get_datetime_string_from_system(),
		"chapter": ChapterManager.get_save_data(),
		"captions": CaptionManager.get_save_data(),
		"world": Game.get_save_data(),
		"player": player.get_save_data() if player else {},
	}
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var path := _slot_path(slot)
	var tmp_path := path + ".tmp"
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_error("Save failed (%s): %s" % [slot, error_string(FileAccess.get_open_error())])
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	# Write to a temp file first, then swap it in, so a crash mid-write
	# can't leave a half-written (corrupt) save behind.
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	var err := DirAccess.rename_absolute(tmp_path, path)
	if err != OK:
		push_error("Save rename failed (%s): %s" % [slot, error_string(err)])
		return false
	game_saved.emit(slot)
	return true


func load_game(slot: String) -> bool:
	var data := read_save(slot)
	if data.is_empty():
		return false
	# Push state into the autoloads first. The world scene then builds itself
	# from that state (e.g. dead zombies don't get spawned).
	ChapterManager.load_save_data(_dict(data, "chapter"))
	CaptionManager.load_save_data(_dict(data, "captions"))
	Game.load_save_data(_dict(data, "world"))
	_pending_player_data = _dict(data, "player")
	game_loaded.emit(slot)
	Game.enter_world_from_save()
	return true


func load_latest() -> bool:
	var slot := latest_slot()
	return slot != "" and load_game(slot)


func has_any_save() -> bool:
	return latest_slot() != ""


## The slot with the newest timestamp, or "" if there are no saves.
func latest_slot() -> String:
	var best := ""
	var best_time := -1.0
	for slot in SLOTS:
		var data := read_save(slot)
		if data.is_empty():
			continue
		var t := float(data.get("timestamp", 0.0))
		if t > best_time:
			best_time = t
			best = slot
	return best


func read_save(slot: String) -> Dictionary:
	var path := _slot_path(slot)
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		push_error("Save file is corrupt: %s" % path)
		return {}
	if int(parsed.get("version", 0)) > SAVE_VERSION:
		push_warning("Save %s was made by a newer version of the game." % path)
	return parsed


func delete_save(slot: String) -> void:
	var path := _slot_path(slot)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


## Called once by the world after a load. Returns {} when not loading.
func take_pending_player_data() -> Dictionary:
	var data := _pending_player_data
	_pending_player_data = {}
	return data


func _slot_path(slot: String) -> String:
	return SAVE_DIR + slot + ".json"


func _dict(data: Dictionary, key: String) -> Dictionary:
	var value: Variant = data.get(key, {})
	return value if value is Dictionary else {}

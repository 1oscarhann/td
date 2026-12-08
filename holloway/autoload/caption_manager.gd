extends Node
## Movie-style captions (autoload "CaptionManager"). Speech only: no sound tags.
##
## Lines are queued and shown one at a time as "SPEAKER: line", coloured per
## speaker, fading in/out, on screen for a time based on their length.
##
##   CaptionManager.say("jamie", "Are you awake?")
##   CaptionManager.play("chapter_01/intro")              # fire and forget
##   if await CaptionManager.play_and_wait("chapter_01/intro"): ...
##   CaptionManager.set_speaker_name("holloway", "HOLLOWAY")
##
## Dialogue ids are "<file>/<conversation>": "chapter_01/intro" is the
## "intro" conversation in res://data/dialogue/chapter_01.json.

signal line_started(speaker_id: String, text: String)
signal line_finished(speaker_id: String, text: String)
## completed is false if the conversation was cut short by clear().
signal conversation_finished(conversation_id: String, completed: bool)
signal queue_empty
## Internal single-argument twin of conversation_finished, so it can be awaited.
signal _conversation_done(result: Dictionary)

const DISPLAY_SCENE := preload("res://ui/caption_display.tscn")
const SPEAKERS_PATH := "res://data/speakers.json"
const DIALOGUE_DIR := "res://data/dialogue/"

# Reading-speed timing, in seconds. ~16 characters per second plus a base.
const BASE_TIME := 1.0
const TIME_PER_CHAR := 0.06
const MIN_TIME := 1.8
const MAX_TIME := 8.0
const GAP_BETWEEN_LINES := 0.2

## Colour the whole line in the speaker colour (true) or just the name (false).
var color_whole_line := true

var _default_color := Color(0.9, 0.9, 0.9)
var _default_speakers: Dictionary = {}  # id -> {"name": String, "color": Color}
var _speakers: Dictionary = {}
var _queue: Array[Dictionary] = []
var _playing := false
## Bumped by clear(); a running queue loop that sees a different value stops.
var _generation := 0
var _dialogue_cache: Dictionary = {}
var _display: CaptionDisplay


func _ready() -> void:
	_load_speakers()
	_display = DISPLAY_SCENE.instantiate()
	add_child(_display)


# --- Public API -------------------------------------------------------------

## Queue a single line. duration < 0 means "work it out from the length".
func say(speaker_id: String, text: String, duration := -1.0) -> void:
	_queue.append(_make_line(speaker_id, text, duration))
	_kick()


## Queue a whole conversation from a dialogue file.
func play(dialogue_id: String) -> void:
	_enqueue_entries(_get_conversation(dialogue_id), 0)
	_queue.append({"type": "end", "id": dialogue_id})
	_kick()


## Queue a conversation and wait for it. Returns false if it was interrupted,
## so story scripts can do: if not await CaptionManager.play_and_wait(id): return
func play_and_wait(dialogue_id: String) -> bool:
	play(dialogue_id)
	while true:
		var result: Dictionary = await _conversation_done
		if result["id"] == dialogue_id:
			return result["completed"]
	return false


## Shows a line instantly for a split second, outside the queue (a memory
## flashing through someone's head). Use when no conversation is playing:
## a queued line finishing would hide it early.
func flash(speaker_id: String, text: String, duration := 0.7) -> void:
	var info := get_speaker(speaker_id)
	_display.flash_line(info["name"], text, info["color"], color_whole_line, duration)


## flash() the first line of a conversation, e.g. "shared/jamie_last_line",
## so the line is written once in the data and reused everywhere.
func flash_conversation(dialogue_id: String, duration := 0.7) -> void:
	var line := first_line_of(dialogue_id)
	if not line.is_empty():
		flash(line["speaker"], line["text"], duration)


## The first spoken line of a conversation (following includes), or {}.
func first_line_of(dialogue_id: String, depth := 0) -> Dictionary:
	if depth > 8:
		return {}
	for entry in _get_conversation(dialogue_id):
		if entry is Dictionary and entry.has("text"):
			return {"speaker": str(entry.get("speaker", "???")), "text": str(entry["text"])}
		if entry is Dictionary and entry.has("include"):
			var included := first_line_of(str(entry["include"]), depth + 1)
			if not included.is_empty():
				return included
	return {}


## Stops everything immediately and empties the queue.
func clear() -> void:
	_generation += 1
	_playing = false
	var cut: Array[String] = []
	for item in _queue:
		if item.get("type") == "end":
			cut.append(item["id"])
	_queue.clear()
	_display.hide_now()
	# Wake anyone waiting on these conversations so they can bail out.
	# This happens synchronously, while the waiting scripts still exist.
	for id in cut:
		_emit_finished(id, false)


func is_busy() -> bool:
	return _playing


## Display name + colour for a speaker id. Unknown ids are shown as written,
## so a line with speaker "???" (or "MAN ON RADIO") just works.
func get_speaker(speaker_id: String) -> Dictionary:
	if _speakers.has(speaker_id):
		return _speakers[speaker_id]
	return {"name": speaker_id, "color": _default_color}


func set_speaker_name(speaker_id: String, display_name: String) -> void:
	var info := get_speaker(speaker_id).duplicate()
	info["name"] = display_name
	_speakers[speaker_id] = info


func set_speaker_color(speaker_id: String, color: Color) -> void:
	var info := get_speaker(speaker_id).duplicate()
	info["color"] = color
	_speakers[speaker_id] = info


## Back to the names/colours in speakers.json (new game).
func reset() -> void:
	clear()
	_speakers = _default_speakers.duplicate(true)


static func duration_for(text: String) -> float:
	return clampf(BASE_TIME + text.length() * TIME_PER_CHAR, MIN_TIME, MAX_TIME)


# --- Save / load ------------------------------------------------------------
# Only names are saved (they change during the story); colours come from data.

func get_save_data() -> Dictionary:
	var names := {}
	for id in _speakers:
		names[id] = _speakers[id]["name"]
	return {"names": names}


func load_save_data(data: Dictionary) -> void:
	_speakers = _default_speakers.duplicate(true)
	var names: Variant = data.get("names", {})
	if names is Dictionary:
		for id in names:
			set_speaker_name(id, str(names[id]))


# --- Queue ------------------------------------------------------------------

func _kick() -> void:
	if _playing:
		return
	_playing = true
	# Deferred so that play_and_wait() is already awaiting before anything
	# (even an empty conversation) can finish.
	_run_queue.call_deferred(_generation)


func _run_queue(generation: int) -> void:
	if generation != _generation:
		return
	while not _queue.is_empty():
		var item: Dictionary = _queue.pop_front()
		match item.get("type"):
			"line":
				await _show_line(item, generation)
			"wait":
				await get_tree().create_timer(item["seconds"], false).timeout
			"rename":
				set_speaker_name(item["id"], item["name"])
			"end":
				_emit_finished(item["id"], true)
		if generation != _generation:
			return  # clear() was called while we were waiting.
	_playing = false
	queue_empty.emit()


func _show_line(item: Dictionary, generation: int) -> void:
	var speaker_id: String = item["speaker"]
	var info := get_speaker(speaker_id)
	_display.show_line(info["name"], item["text"], info["color"], color_whole_line)
	line_started.emit(speaker_id, item["text"])
	await get_tree().create_timer(item["duration"], false).timeout
	if generation != _generation:
		return
	await _display.hide_line()
	line_finished.emit(speaker_id, item["text"])
	await get_tree().create_timer(GAP_BETWEEN_LINES, false).timeout


func _emit_finished(id: String, completed: bool) -> void:
	conversation_finished.emit(id, completed)
	_conversation_done.emit({"id": id, "completed": completed})


func _make_line(speaker_id: String, text: String, duration: float) -> Dictionary:
	return {
		"type": "line",
		"speaker": speaker_id,
		"text": text,
		"duration": duration if duration > 0.0 else duration_for(text),
	}


# --- Dialogue files ---------------------------------------------------------
# Entry formats inside a conversation array:
#   {"speaker": "jamie", "text": "...", "duration": 3.0}   duration optional
#   {"wait": 1.5}                                          pause, no caption
#   {"rename": "cordon_voice", "to": "CORDON"}             rename mid-conversation
#   {"include": "shared/jamie_last_line"}                  splice in another conversation

func _enqueue_entries(entries: Array, depth: int) -> void:
	if depth > 8:
		push_error("Dialogue includes nested too deep (loop?)")
		return
	for entry in entries:
		if not entry is Dictionary:
			continue
		if entry.has("text"):
			_queue.append(_make_line(str(entry.get("speaker", "???")), str(entry["text"]), float(entry.get("duration", -1.0))))
		elif entry.has("wait"):
			_queue.append({"type": "wait", "seconds": float(entry["wait"])})
		elif entry.has("rename"):
			_queue.append({"type": "rename", "id": str(entry["rename"]), "name": str(entry.get("to", "???"))})
		elif entry.has("include"):
			_enqueue_entries(_get_conversation(str(entry["include"])), depth + 1)


func _get_conversation(dialogue_id: String) -> Array:
	var parts := dialogue_id.split("/", true, 1)
	if parts.size() != 2:
		push_error("Dialogue id must look like 'file/conversation': %s" % dialogue_id)
		return []
	var file_key := parts[0]
	if not _dialogue_cache.has(file_key):
		_dialogue_cache[file_key] = JsonUtil.read_file(DIALOGUE_DIR + file_key + ".json", {})
	var file_data: Variant = _dialogue_cache[file_key]
	var conversations: Variant = file_data.get("conversations", {}) if file_data is Dictionary else {}
	if not conversations is Dictionary or not conversations.has(parts[1]):
		push_error("Dialogue not found: %s" % dialogue_id)
		return []
	var lines: Variant = conversations[parts[1]]
	return lines if lines is Array else []


func _load_speakers() -> void:
	var data: Variant = JsonUtil.read_file(SPEAKERS_PATH, {})
	if not data is Dictionary:
		return
	_default_color = Color.html(str(data.get("default_color", "#e6e6e6")))
	var speakers: Variant = data.get("speakers", {})
	if speakers is Dictionary:
		for id in speakers:
			var s: Dictionary = speakers[id]
			_default_speakers[id] = {
				"name": str(s.get("name", id)),
				"color": Color.html(str(s.get("color", "#e6e6e6"))),
			}
	_speakers = _default_speakers.duplicate(true)

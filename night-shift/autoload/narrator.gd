extends Node
## Narrator (autoload): the voice at the bottom of the screen.
##
## The only entry point is `say(line_id)`. Lines live in data/narrator_lines.json:
##   "line_id": {
##     "text": "lowercase, short (a full stop is a beat, never shown)",
##     "voice": "W" or "T",  # W the worker, T the Thing imitating the worker
##                           # (see BottomText; never named in the game)
##     "priority": 0-3,   # >= QUEUE_MIN_PRIORITY waits in a queue when the voice is busy
##     "once": true,      # never repeat in one playthrough (default true)
##     "min_gap": 20,     # optional: override the global cooldown for this line
##     "max_wait": 12,    # optional: seconds it may sit in the queue before going stale
##     "interrupt_by": id,      # optional: cut off mid-line (after "interrupt_after"
##     "interrupt_after": 1.0,  #   s, default 1), erased fast, replaced by that line
##     "strike_by": id,         # optional: struck through once typed, that line underneath
##     "pre_silence": 2.0,      # optional: the world goes quiet this long before it types
##     "hold": 6.0              # optional: hold on screen this long (else by length)
##   }
## The lines a sequence brings in (interrupt_by / strike_by) ignore the cooldown.
##
## Rules enforced here (see design doc, "Bottom text"):
##  - rare: one global cooldown, never two lines within `global_cooldown` seconds
##  - no repeats: a played set, cleared only when a new playthrough starts
##  - busy handling: low-priority lines are dropped, important ones queue briefly
## Display is delegated to the BottomText label, which registers itself.

signal line_started(id: String, text: String)
signal line_finished(id: String)

const LINES_PATH := "res://data/narrator_lines.json"
## Lines with at least this priority queue up instead of being dropped.
const QUEUE_MIN_PRIORITY := 2
const DEFAULT_MAX_WAIT := 12.0

## Rule 11: never two lines within this many seconds.
var global_cooldown := 20.0

var _lines: Dictionary = {}
var _played: Dictionary = {}
var _queue: Array = []          # [{id, priority, expires}], highest priority first
var _last_start := -1000.0
var _busy := false
var _current := ""
var _display = null             # BottomText (type_line, erase_row, strike_row, hold_and_fade)

## For F3: the last line said, and in which voice.
var last_id := ""
var last_text := ""
var last_voice := ""
## Zone 4: how far the two voices have run into each other (0..1).
var blend := 0.0:
	set(v):
		blend = clampf(v, 0.0, 1.0)
		if _display != null and is_instance_valid(_display):
			_display.blend = blend
## Optional: returns the ids of lines whose triggers are armed right now (F3).
var armed_provider: Callable


func _ready() -> void:
	_load_lines()


# --------------------------------------------------------------------------- API

## Ask the voice to say a line. Returns true if it started speaking right now.
func say(id: String) -> bool:
	if not _lines.has(id):
		push_warning("Narrator: unknown line '%s'" % id)
		return false
	var line: Dictionary = _lines[id]
	if bool(line.get("once", true)) and _played.has(id):
		return false
	if id == _current or _is_queued(id):
		return false
	if _can_speak(line):
		_speak(id)
		return true
	var priority := int(line.get("priority", 1))
	if priority >= QUEUE_MIN_PRIORITY:
		_queue.append({
			"id": id,
			"priority": priority,
			"expires": _now() + float(line.get("max_wait", DEFAULT_MAX_WAIT)),
		})
		_queue.sort_custom(func(a, b): return a.priority > b.priority)
	return false


## The ending: say this now, whatever's going on (cuts off any line being
## typed, drops the queue, ignores the cooldown). Still only once.
func force_say(id: String) -> bool:
	if not _lines.has(id) or _played.has(id):
		return false
	_queue.clear()
	_busy = false
	_current = ""
	_speak(id)
	return true


func has_played(id: String) -> bool:
	return _played.has(id)


func is_speaking() -> bool:
	return _busy


## Seconds until the global cooldown allows another line (debug overlay).
func cooldown_left() -> float:
	return maxf(0.0, global_cooldown - (_now() - _last_start))


## Its voice ("W" or "T"), for tests and F3.
func voice_of(id: String) -> String:
	return str(_lines.get(id, {}).get("voice", "W"))


func text_of(id: String) -> String:
	return str(_lines.get(id, {}).get("text", ""))


func line_ids() -> Array:
	return _lines.keys()


## F3: the last line and its voice, the cooldown, what's queued and armed.
func debug_line() -> String:
	var q := PackedStringArray()
	for e in _queue:
		q.append(str(e.id))
	var armed: Array = armed_provider.call() if armed_provider.is_valid() else []
	return "VOICE: last %s%s   cooldown %.0f s%s   blend %.1f\n  armed: %s%s" % [
		("[%s] \"%s\"" % [last_voice, last_text]) if last_id != "" else "none",
		" (speaking)" if _busy else "",
		cooldown_left(), ("   queued: " + ", ".join(q)) if q.size() > 0 else "",
		blend, ", ".join(armed) if armed.size() > 0 else "none",
		("   (%d said)" % _played.size())]


## Called by BottomText when it enters the tree.
func register_display(display) -> void:
	# A new screen (scene change) mid-line: the old display is gone, so the
	# line it was showing will never report done. Don't stay busy forever.
	_busy = false
	_current = ""
	_seq += 1
	_display = display
	display.blend = blend
	if not display.line_done.is_connected(_on_line_done):
		display.line_done.connect(_on_line_done)


## New playthrough: forget everything that was said.
## Silence: nothing queued, whatever's being typed stops and goes (the ending
## starts like this; then only its own words are said). Lines already said
## stay said.
func hush() -> void:
	_queue.clear()
	_busy = false
	_current = ""
	_seq += 1
	if _display != null and is_instance_valid(_display):
		_display.begin()


func reset() -> void:
	_played.clear()
	_queue.clear()
	_busy = false
	_current = ""
	_last_start = -1000.0
	_seq += 1
	last_id = ""
	last_text = ""
	last_voice = ""
	blend = 0.0


# ---------------------------------------------------------------------- internals

func _process(_delta: float) -> void:
	_clock += _delta
	if _busy or _queue.is_empty():
		return
	var now := _now()
	for i in range(_queue.size() - 1, -1, -1):
		if float(_queue[i].expires) < now:
			_queue.remove_at(i)
	for i in _queue.size():
		var id: String = _queue[i].id
		if _can_speak(_lines[id]):
			_queue.remove_at(i)
			_speak(id)
			return


func _can_speak(line: Dictionary) -> bool:
	if _busy:
		return false
	var gap := float(line.get("min_gap", global_cooldown))
	return _now() - _last_start >= gap


var _seq := 0

func _speak(id: String) -> void:
	_seq += 1
	var seq := _seq
	_busy = true
	_current = id
	_last_start = _now()
	var line: Dictionary = _lines[id]
	if line.has("pre_silence"):
		# The world goes quiet first (the title drop).
		var hush := float(line.pre_silence) + float(line.get("hold", 4.0))
		AudioDirector.hush_drone(hush)
		if GameState.get("pacing") != null and GameState.pacing != null:
			GameState.pacing.hush(hush, false)
		await get_tree().create_timer(float(line.pre_silence), false).timeout
		if seq != _seq:
			return
	_mark(id)
	var hold := float(line.get("hold", -1.0))
	if _display == null or not is_instance_valid(_display):
		# No BottomText in the scene (e.g. running a test scene): log it instead.
		print("[narrator %s] %s" % [voice_of(id), line.text])
		for key in ["interrupt_by", "strike_by"]:
			if line.has(key) and _lines.has(line[key]):
				_mark(str(line[key]))
				print("[narrator %s] %s" % [voice_of(line[key]), _lines[line[key]].text])
		get_tree().create_timer(3.0, false).timeout.connect(func(): if seq == _seq: _on_line_done())
		return
	var d = _display
	var run: int = d.begin()
	d.struggle = bool(line.get("struggle", false))
	if line.has("interrupt_by") and _lines.has(line.interrupt_by):
		# Cut off mid-word, wiped, and the other voice takes over.
		var other: String = line.interrupt_by
		if not await d.type_line(0, line.text, voice_of(id), float(line.get("interrupt_after", 1.0))):
			return
		if not await d.erase_row(0, true):
			return
		_mark(other)
		if not await d.type_line(0, _lines[other].text, voice_of(other)):
			return
		hold = float(_lines[other].get("hold", hold))
	elif line.has("strike_by") and _lines.has(line.strike_by):
		# Typed, a beat, struck through; the other voice underneath.
		var other: String = line.strike_by
		if not await d.type_line(0, line.text, voice_of(id)):
			return
		await get_tree().create_timer(0.7, false).timeout
		if not is_instance_valid(d) or not d.is_current(run):
			return
		if not await d.strike_row(0, 0.3):
			return
		_mark(other)
		if not await d.type_line(1, _lines[other].text, voice_of(other)):
			return
		hold = maxf(hold, 3.5)
	elif line.has("finished_by") and _lines.has(line.finished_by):
		# One sentence, two voices: W types the start (slowly, a mistake, put
		# right), and T finishes it all at once, on the same line. The line is
		# centred on the whole sentence from the start: the gap is waiting.
		var other: String = line.finished_by
		var rest: String = " " + str(_lines[other].text)
		if not await d.type_line(0, line.text, voice_of(id), -1.0, rest):
			return
		await get_tree().create_timer(float(line.get("finish_after", 0.5)), false).timeout
		if not is_instance_valid(d) or not d.is_current(run):
			return
		_mark(other)
		d.append_now(0, rest, voice_of(other))
		hold = float(_lines[other].get("hold", hold))
	else:
		if not await d.type_line(0, line.text, voice_of(id)):
			return
	if not is_instance_valid(d) or not d.is_current(run):
		return
	if await d.hold_and_fade(hold) and seq == _seq:
		_on_line_done()


## Said: never again this playthrough, and it's the last line (F3).
func _mark(id: String) -> void:
	_played[id] = true
	last_id = id
	last_text = str(_lines[id].text)
	last_voice = voice_of(id)
	line_started.emit(id, last_text)


func _on_line_done() -> void:
	var id := _current
	_busy = false
	_current = ""
	line_finished.emit(id)


func _is_queued(id: String) -> bool:
	for q in _queue:
		if q.id == id:
			return true
	return false


## Game time: stops while the game is paused (queued lines don't expire).
var _clock := 0.0


func _now() -> float:
	return _clock


func _load_lines() -> void:
	if not FileAccess.file_exists(LINES_PATH):
		push_error("Narrator: missing %s" % LINES_PATH)
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(LINES_PATH))
	if parsed is Dictionary:
		_lines = parsed
	else:
		push_error("Narrator: %s is not a JSON object" % LINES_PATH)

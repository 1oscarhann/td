class_name BottomText
extends Label
## The voice at the bottom of the screen, as seen. Narrator decides WHAT and
## WHEN; this decides HOW. There are two voices, never named in the game:
##
##  W, the worker (the last person on this shift): types like a person.
##    - a random delay per letter (40-120 ms), now and then a 300-600 ms pause
##      mid-line (always at a full stop in the script: the stop itself is never
##      shown);
##    - about 1 line in 4 has a typo: a wrong letter (a neighbouring key), a
##      letter or two more, a beat, backspaced, retyped.
##  T, the Thing imitating the worker: types perfectly.
##    - a fixed 55 ms a letter, no pauses, never a mistake;
##    - +1 px between letters and 10% brighter;
##    - now and then a single letter flickers to a wrong one for one frame.
##  The difference is meant to be subtle: you notice it on the second or third
##  lie, not the first.
##  Zone 4 (Narrator.blend 0..1): W's timing evens out and its typos stop; T's
##  letters drift off the line.
##
## Lowercase, no full stops, the project's pixel font, near the bottom. A faint
## static hiss while typing; no beeps. A backspace makes a soft key tap.
## Narrator drives it with the coroutines below (type_line, erase_row,
## strike_row, hold_and_fade); it draws everything itself in _draw().

signal line_done

const W_DELAY := Vector2(0.04, 0.12)
const W_PAUSE := Vector2(0.3, 0.6)
const W_PAUSE_CHANCE := 0.16          # at a space
const W_TYPO_CHANCE := 0.25           # per line
const T_DELAY := 0.055
const T_SPACING := 1.0
const T_BRIGHT := 1.1
const T_FLICKER_CHANCE := 0.45        # per line: one letter, one frame
const ROW_GAP := 20.0                 # VT323 at 20: a 20 px line

@export_range(0.0, 1.0) var base_opacity := 0.85
@export var fade_time := 1.0
## Chance a (W) line lingers for `linger_time` instead of the normal hold.
@export_range(0.0, 1.0) var linger_chance := 0.03
@export var linger_time := 9.0

## Zone 4: how far the two styles have run into each other (Narrator sets it).
var blend := 0.0
## The next W line is W fighting for the hands (zone 4's takeover, the
## ending): slow, uneven keys, always a typo (even in a short word), whatever
## the blend. One-shot: the next W type_line uses it up.
var struggle := false

## What's on screen: up to two rows.
##   {"text": shown so far, "full": the final text (for centring), "voice",
##    "strike": 0..1, "flick": index or -1, "flick_ch"}
var rows: Array = []
var _hiss: AudioStreamPlayer
var _back: AudioStreamPlayer
var _row_shift := 0.0              # row 0 moves up when a second row appears
var _t := 0.0
var _run := 0

const KEY_NEIGHBOURS := {
	"a": "sqz", "b": "vn", "c": "xv", "d": "sfe", "e": "wrd", "f": "dgr", "g": "fht", "h": "gjy",
	"i": "uok", "j": "hku", "k": "jli", "l": "ko", "m": "n", "n": "bm", "o": "ipl", "p": "o",
	"q": "w", "r": "et", "s": "adw", "t": "ry", "u": "yi", "v": "cb", "w": "qe", "x": "zc",
	"y": "tu", "z": "x",
}


func _ready() -> void:
	text = ""
	modulate.a = 0.0
	_hiss = AudioStreamPlayer.new()
	_hiss.stream = AudioDirector.get_stream("hiss")
	_hiss.volume_db = -30.0
	add_child(_hiss)
	_back = AudioStreamPlayer.new()
	_back.stream = AudioDirector.get_stream("key_back")
	_back.volume_db = -14.0
	add_child(_back)
	Narrator.register_display(self)
	# The terminal font, both voices (art pass 2). W and T differ in timing,
	# spacing and brightness, not in the font.
	add_theme_font_override("font", GameFonts.text())
	_base_font_size = GameFonts.TEXT_SIZE
	Settings.changed.connect(func(k): if k == "text_size": _apply_text_size())
	_apply_text_size()


## Settings: the bottom text normal or large.
var _base_font_size := 0
const LARGE_SCALE := 1.4


func _apply_text_size() -> void:
	var fs := _base_font_size
	if Settings.text_size == "large":
		fs = GameFonts.TEXT_LARGE              # (25: VT323's own pixel size, still crisp)
	add_theme_font_size_override("font_size", fs)
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	if blend > 0.0 and not rows.is_empty():
		queue_redraw()                  # T's letters drift


## A new line: clear the screen and fade in.
func begin() -> int:
	_run += 1
	rows.clear()
	_row_shift = 0.0
	modulate.a = base_opacity
	queue_redraw()
	return _run


func is_current(run: int) -> bool:
	return run == _run


## Type `line` into `row` in `voice`. With `cut_after` >= 0, it stops typing
## after that many seconds (an interruption: the caller erases it). Returns
## false if a newer line took over meanwhile.
## `reserve`: text another voice will finish the line with (append_now); the
## row is centred on the whole sentence from the first letter.
func type_line(row: int, line: String, voice: String, cut_after := -1.0, reserve := "") -> bool:
	var run := _run
	var clean := _clean(line)
	while rows.size() <= row:
		rows.append({"text": "", "full": "", "voice": voice, "strike": 0.0, "flick": -1, "flick_ch": ""})
	var r: Dictionary = rows[row]
	r.voice = voice
	r.full = clean
	r.text = ""
	r.reserve = _clean(reserve)
	r.tail = ""
	if row == 1:
		var tw := create_tween()
		tw.tween_property(self, "_row_shift", -ROW_GAP * 0.5, 0.15)
	_hiss.play()
	var started := _t
	var fighting := struggle and voice == "W"
	if voice == "W":
		struggle = false
	var steps := _w_steps(line, fighting) if voice == "W" else _t_steps(clean)
	var flick_at := randi() % maxi(1, clean.length()) if voice == "T" and randf() < T_FLICKER_CHANCE else -1
	for st in steps:
		if cut_after >= 0.0 and _t - started >= cut_after:
			break
		match st[0]:
			"type":
				r.text += st[1]
			"back":
				r.text = r.text.substr(0, r.text.length() - 1)
				_back.volume_db = -20.0
				_back.play()
		queue_redraw()
		if flick_at >= 0 and r.text.length() == flick_at + 2 and r.text[flick_at] != " ":
			await _flicker(r, flick_at)
			flick_at = -1
			if run != _run:
				return false
		await get_tree().create_timer(st[2], false).timeout
		if run != _run:
			_hiss.stop()
			return false
	_hiss.stop()
	if flick_at >= 0:
		r["pending_flick"] = true       # it'll flicker while it's held instead
	return true


## The rest of a row, all at once, in another voice (the title drop: W
## starts it, T finishes it in a single frame).
func append_now(row: int, text: String, voice: String) -> void:
	if row >= rows.size():
		return
	var r: Dictionary = rows[row]
	r.tail = _clean(text)
	r.tail_voice = voice
	r.full = String(r.full) + String(r.tail)
	queue_redraw()


## Erase a row. Fast = an interruption: wiped back to nothing in a rattle of
## backspaces.
func erase_row(row: int, fast := true) -> bool:
	var run := _run
	if row >= rows.size():
		return true
	var r: Dictionary = rows[row]
	var n := 0
	while r.text.length() > 0:
		r.text = r.text.substr(0, r.text.length() - 1)
		if n % 2 == 0:
			_back.volume_db = -12.0
			_back.play()
		n += 1
		queue_redraw()
		await get_tree().create_timer(0.018 if fast else 0.06, false).timeout
		if run != _run:
			return false
	return true


## Strike a row through: a line drawn across it, left to right.
func strike_row(row: int, time := 0.3) -> bool:
	var run := _run
	if row >= rows.size():
		return true
	var r: Dictionary = rows[row]
	var t := 0.0
	while t < time:
		await get_tree().process_frame
		if run != _run:
			return false
		t += get_process_delta_time()
		r.strike = clampf(t / time, 0.0, 1.0)
		queue_redraw()
	r.strike = 1.0
	queue_redraw()
	return true


## Hold what's on screen, then fade it (never vanish). `hold` < 0: by length.
func hold_and_fade(hold := -1.0) -> bool:
	var run := _run
	var longest := 0
	var w_only := true
	for r in rows:
		longest = maxi(longest, String(r.full).length())
		if r.voice != "W":
			w_only = false
	if hold < 0.0:
		hold = clampf(1.5 + longest * 0.08, 2.0, 4.0)
		if w_only and randf() < linger_chance:
			hold = linger_time
	var held := 0.0
	while held < hold:
		for r in rows:
			if r.get("pending_flick", false) and held > hold * 0.4:
				r.pending_flick = false
				await _flicker(r, randi() % maxi(1, String(r.text).length()))
				if run != _run:
					return false
		await get_tree().create_timer(0.1, false).timeout
		if run != _run:
			return false
		held += 0.1
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, fade_time)
	await tw.finished
	if run != _run:
		return false
	rows.clear()
	queue_redraw()
	return true


## Old single-call API (tests, anything without Narrator's sequencing).
func show_line(line: String, _glitch := 0.0, voice := "W") -> void:
	var run := begin()
	if await type_line(0, line, voice) and is_current(run):
		if await hold_and_fade() and is_current(run):
			line_done.emit()


# --------------------------------------------------------------------- styles

## Lowercase, and no full stops (a stop in the script is a beat, not a dot).
func _clean(line: String) -> String:
	return line.to_lower().replace(". ", " ").replace(".", "")


## W: [["type", ch, delay] / ["back", "", delay]], human.
func _w_steps(line: String, fighting := false) -> Array:
	var even := 0.0 if fighting else clampf(blend, 0.0, 1.0)   # zone 4: it evens out (not when it's fighting)
	var src := line.to_lower()
	var out: Array = []
	# Beats where the script had a full stop.
	var beats := {}
	var clean := ""
	var i := 0
	while i < src.length():
		if src[i] == ".":
			beats[clean.length()] = true
			if i + 1 < src.length() and src[i + 1] == " ":
				clean += " "
				i += 1
		else:
			clean += src[i]
		i += 1
	# One typo in ~1 line in 4: pick a letter inside a word of 3+ letters.
	var typo_at := -1
	if fighting or (randf() < W_TYPO_CHANCE * (1.0 - even) and clean.length() >= 8):
		var cands := []
		for k in range(1 if fighting else 2, clean.length() if fighting else clean.length() - 1):
			if clean[k] != " " and clean[k - 1] != " " and KEY_NEIGHBOURS.has(clean[k]):
				cands.append(k)
		if not cands.is_empty():
			typo_at = cands[randi() % cands.size()]
	var k := 0
	while k < clean.length():
		var ch := clean[k]
		if k == typo_at:
			# The wrong key, maybe a letter or two more, a beat, then back.
			var wrong: String = KEY_NEIGHBOURS[ch][randi() % String(KEY_NEIGHBOURS[ch]).length()]
			out.append(["type", wrong, _w_delay(even)])
			var extra := 0
			var n_extra := randi_range(0, 2)
			while extra < n_extra and k + 1 + extra < clean.length() and clean[k + 1 + extra] != " ":
				out.append(["type", clean[k + 1 + extra], _w_delay(even)])
				extra += 1
			out[out.size() - 1][2] += randf_range(0.2, 0.4)
			for b in extra + 1:
				out.append(["back", "", randf_range(0.06, 0.09)])
		var d := _w_delay(even)
		if fighting:
			d = d * 2.2 + (randf_range(0.25, 0.7) if randf() < 0.35 else 0.0)   # the hand won't do it
		if beats.has(k + 1):
			d += randf_range(W_PAUSE.x, W_PAUSE.y)
		elif ch == " " and randf() < W_PAUSE_CHANCE * (1.0 - even):
			d += randf_range(W_PAUSE.x, W_PAUSE.y)
		out.append(["type", ch, d])
		k += 1
	return out


func _w_delay(even: float) -> float:
	return lerpf(randf_range(W_DELAY.x, W_DELAY.y), T_DELAY, even * 0.8)


## T: every letter the same 55 ms, no pauses, no mistakes.
func _t_steps(clean: String) -> Array:
	var out: Array = []
	for ch in clean:
		out.append(["type", ch, T_DELAY])
	return out


## One frame of the wrong letter.
func _flicker(r: Dictionary, idx: int) -> void:
	if idx < 0 or idx >= String(r.text).length() or r.text[idx] == " ":
		return
	r.flick = idx
	r.flick_ch = char(randi_range(97, 122))
	queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame             # (drawn on exactly one of them)
	r.flick = -1
	queue_redraw()


# ---------------------------------------------------------------------- draw

func _draw() -> void:
	if rows.is_empty():
		return
	var font := get_theme_font("font")
	var fsize := get_theme_font_size("font_size")
	var base_col := get_theme_color("font_color")
	var shadow := get_theme_color("font_shadow_color")
	var cy := size.y * 0.5 + _row_shift
	for ri in rows.size():
		var r: Dictionary = rows[ri]
		var t_voice: bool = r.voice == "T"
		var spacing := T_SPACING if t_voice else 0.0
		var col := base_col
		if t_voice:
			col = Color(minf(base_col.r * T_BRIGHT, 1.0), minf(base_col.g * T_BRIGHT, 1.0), minf(base_col.b * T_BRIGHT, 1.0), base_col.a)
		var tail: String = r.get("tail", "")
		var tail_t: bool = str(r.get("tail_voice", "T")) == "T"
		var tail_sp := T_SPACING if tail_t else 0.0
		var head: String = String(r.full).substr(0, String(r.full).length() - tail.length()) if tail != "" else String(r.full)
		var after: String = tail if tail != "" else str(r.get("reserve", ""))
		var width := 0.0
		for ch in head:
			width += font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x + spacing
		for ch in after:
			width += font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x + tail_sp
		width -= tail_sp if after != "" else spacing
		var x := floorf((size.x - width) * 0.5)
		var base_y := floorf(cy + ri * ROW_GAP + font.get_ascent(fsize) * 0.5 - 1.0)
		var shown: String = r.text
		for i in shown.length():
			var ch := shown[i]
			if i == int(r.flick):
				ch = r.flick_ch
			var off := Vector2.ZERO
			if t_voice and blend > 0.0:
				# Zone 4: T's letters drift off the line, slowly.
				off = Vector2(sin(_t * 0.9 + i * 2.1) * 0.6, sin(_t * 0.7 + i * 1.3) * 1.4) * blend
				off = off.round()
			draw_string(font, Vector2(x, base_y) + off + Vector2(1, 1), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, shadow)
			draw_string(font, Vector2(x, base_y) + off, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)
			x += font.get_string_size(shown[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x + spacing
		if tail != "":
			# The other voice's half, all there at once.
			var tcol := base_col
			if tail_t:
				tcol = Color(minf(base_col.r * T_BRIGHT, 1.0), minf(base_col.g * T_BRIGHT, 1.0), minf(base_col.b * T_BRIGHT, 1.0), base_col.a)
			for i in tail.length():
				var off := Vector2.ZERO
				if tail_t and blend > 0.0:
					off = (Vector2(sin(_t * 0.9 + (i + 7) * 2.1) * 0.6, sin(_t * 0.7 + (i + 7) * 1.3) * 1.4) * blend).round()
				draw_string(font, Vector2(x, base_y) + off + Vector2(1, 1), tail[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, shadow)
				draw_string(font, Vector2(x, base_y) + off, tail[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, tcol)
				x += font.get_string_size(tail[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x + tail_sp
		if float(r.strike) > 0.0:
			var sx := floorf((size.x - width) * 0.5)
			var sy := base_y - floorf(font.get_ascent(fsize) * 0.32)
			draw_line(Vector2(sx - 1, sy), Vector2(sx - 1 + (width + 2) * float(r.strike), sy), col, 1.0)

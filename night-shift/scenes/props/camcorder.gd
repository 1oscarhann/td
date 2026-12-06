class_name Camcorder
extends Node2D
## THE TAPE (zone 2, once in the whole game). An old camcorder on a wall shelf
## in the small side room off the hub (Z2-7, through Z2-4's ajar door). Its
## little flip-out screen glows. Press E and it plays: about 40 s of
## first-person found footage (scenes/tape/tape_view.gd). Never repeated,
## never explained, it never says who filmed it.
##
## Rules:
##  - it only plays after the hiding lesson, and only while the Thing isn't
##    hunting you, isn't in this room and isn't coming through its door;
##  - while it plays the room is safe: the level bars this room's doors to the
##    Thing (TestLevel.bar_room) until the tape is closed;
##  - Esc or E stops it at any point (you miss the end);
##  - after: nothing behind you. 2 s later the red REC light comes on by
##    itself, with a tiny beep. 1.5 s after that the door creaks open, slowly:
##    the Thing comes through it 3 s later, looks round the shelf (not near
##    the cupboard) and goes back out the way it came. The cupboard round the
##    beam is the way out (the usual fairness rules: ~1.5 s walk from here,
##    out of the doorway's sight; hold your breath as it passes);
##  - it saves as watched (SaveStates key "camcorder"). After a reload it's a
##    dead prop: screen dark, nothing to press.
## It also keeps the trail the tape is built from: which sections you walked
## through and when (real clock), and the hiding spots you used.
## Root: on the floor under the shelf.

signal tape_started
signal tape_closed(seconds: float, completed: bool)

const VIEW := preload("res://scenes/tape/tape_view.gd")
## Aftermath timings, from the moment the tape closes.
const REC_AT := 2.0
const CREAK_AT := 3.5
const CREAK_LEAD := 3.0          # the slow creak, then it's through
## The shelf's top (px above the floor).
const SHELF_Y := -30.0

var level = null
var requires_two_hands := false
## Played (or stopped) once: it never plays again. Saved.
var watched := false
## A reload of a watched tape: the screen's dark, the light's off, that's all.
var dead := false
var playing := false
var rec_on := false
## The room it's in (the level's section id).
var room_id := ""
## The aftermath: -1 none yet, else seconds since the tape closed.
var after_t := -1.0
var after_step := ""             # "", "rec", "creak", "done", "skipped: ..."
var stopped_at := -1.0           # how far you watched (s)
var completed := false
var last_why := ""               # why it can't play right now (F3)

## The trail: section id -> real unix time you first walked into it; and the
## hiding spots you used, in order ([{sec, kind}]).
var trail: Dictionary = {}
var hides_used: Array = []

var _view = null
var _t := 0.0
var _light: PointLight2D
var _rec_light: PointLight2D
var _last_sec := ""
var _last_spot = null
var _aborting := false


func _ready() -> void:
	z_index = -1
	add_to_group("camcorder")
	var area := Area2D.new()
	area.collision_layer = GameState.LAYER_INTERACT
	area.collision_mask = GameState.LAYER_PLAYER
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(30, 44)
	shape.shape = rect
	shape.position = Vector2(0, -22)
	area.add_child(shape)
	add_child(area)
	# The little screen's glow: pale, cold, small. Lights the wall, never a creature.
	_light = PointLight2D.new()
	_light.texture = LightTextures.radial(128)
	_light.texture_scale = 0.55
	_light.color = Color(0.62, 0.78, 0.95)
	_light.energy = 0.75
	_light.range_item_cull_mask = GameState.LIGHT_ENV
	_light.position = Vector2(5, SHELF_Y - 4)
	add_child(_light)
	_rec_light = PointLight2D.new()
	_rec_light.texture = LightTextures.radial(64)
	_rec_light.texture_scale = 0.35
	_rec_light.color = Color(1.0, 0.12, 0.08)
	_rec_light.energy = 0.0
	_rec_light.range_item_cull_mask = GameState.LIGHT_ENV
	_rec_light.position = Vector2(-4, SHELF_Y - 8)
	add_child(_rec_light)
	if level != null:
		room_id = str(level.section_at(global_position + Vector2(0, -8)).get("id", ""))
	queue_redraw()


# ------------------------------------------------------------------ interact

func can_interact() -> bool:
	last_why = gate()
	return last_why == ""


## Why it won't play right now ("" = it will). Shown in F3.
func gate() -> String:
	if dead:
		return "dead prop (watched, reloaded)"
	if watched:
		return "watched"
	if playing:
		return "playing"
	if not lesson_done():
		return "the hiding lesson isn't done"
	var p = GameState.player
	if p == null or p.is_hidden or p.held or p.climbing or p.input_locked:
		return "you're busy"
	var t = level.thing if level != null else null
	if t != null and is_instance_valid(t) and not t.puppet:
		if t.is_hunting():
			return "it's hunting you"
		if t.visible and t.following_door() == null and str(level.section_at(t.global_position).get("id", "")) == room_id:
			return "it's in this room"
		var fd = t.following_door()
		if fd != null and str(level.section_at(fd.global_position).get("id", "")) == room_id:
			return "it's coming through the door"
		var into = t.get("_entering")
		if into != null and is_instance_valid(into) and level.back_door(str(into.target)) != null \
				and str(level.section_at(level.back_door(str(into.target)).global_position).get("id", "")) == room_id:
			return "it's coming through the door"
	return ""


func lesson_done() -> bool:
	for l in get_tree().get_nodes_in_group("thing_lesson"):
		if l.step != l.Step.DONE:
			return false
	return true


func get_progress() -> float:
	return 0.0


func get_interact_point() -> Vector2:
	return global_position + Vector2(0, -26)


func get_prompt_point() -> Vector2:
	return global_position + Vector2(0, SHELF_Y - 22)


func interact_hold(_by: Node, _delta: float) -> void:
	if can_interact():
		play()


func interact_release() -> void:
	pass


# ---------------------------------------------------------------------- play

## Press play. The room is barred to the Thing until it's closed.
func play() -> void:
	if playing or watched or dead:
		return
	var p = GameState.player
	var ui = get_tree().current_scene.get_node_or_null("UI") if get_tree().current_scene != null else null
	playing = true
	watched = true
	if level != null:
		level.bar_room(room_id, true)
		if level.pacing != null:
			level.pacing.hush(60.0, false)          # nothing else happens while it plays
	if p != null:
		p.input_locked = true
		p.velocity = Vector2.ZERO
	AudioDirector.play_at("click", global_position + Vector2(0, SHELF_Y), -14.0, 0.05, 300.0, 1.4)
	_view = VIEW.new()
	_view.context = tape_context()
	_view.closed.connect(_on_tape_closed)
	if ui != null:
		ui.add_child(_view)
	else:
		get_tree().root.add_child(_view)
	_view.start()
	tape_started.emit()
	queue_redraw()


## What the tape is built from: tonight, the route you took and when, the spot
## you hid in, and how you're standing right now.
func tape_context() -> Dictionary:
	var p = GameState.player
	var now := Time.get_unix_time_from_system()
	var spot := ""
	var spot_sec := ""
	for h in hides_used:
		if str(h.sec) in ["B1", "Z2-1", "Z2-3", "Z2-4"]:
			spot = str(h.kind)
			spot_sec = str(h.sec)
	return {
		"now": now,
		"trail": trail.duplicate(),
		"spot": spot,
		"spot_sec": spot_sec,
		"facing": int(p.facing) if p != null else 1,
		"crouched": bool(p.crouching) if p != null else false,
	}


func is_playing() -> bool:
	return playing and _view != null and is_instance_valid(_view)


func view():
	return _view if _view != null and is_instance_valid(_view) else null


## Stop it from outside (a restart from the pause menu, a death): no aftermath.
func abort() -> void:
	if _view != null and is_instance_valid(_view):
		_aborting = true
		_view.stop(false)
		_aborting = false


func _on_tape_closed(seconds: float, done: bool) -> void:
	playing = false
	stopped_at = seconds
	completed = done
	_view = null
	var p = GameState.player
	if p != null:
		p.input_locked = false
	after_t = 0.0
	after_step = ""
	if _aborting:
		after_step = "skipped: restarted from the pause menu"
		if level != null:
			level.bar_room(room_id, false)
		tape_closed.emit(seconds, done)
		queue_redraw()
		return
	if level != null and level.pacing != null:
		level.pacing.hush(CREAK_AT + CREAK_LEAD + 0.5, false)
	SaveStates.request_autosave()             # it saves as watched
	tape_closed.emit(seconds, done)
	queue_redraw()


## A reload of a watched tape (SaveStates): a dead prop from here on.
func set_dead() -> void:
	watched = true
	dead = true
	rec_on = false
	after_step = "done"
	_light.energy = 0.0
	_rec_light.energy = 0.0
	queue_redraw()


# -------------------------------------------------------------- the aftermath

func _process(delta: float) -> void:
	_t += delta
	_track()
	if not dead:
		# The screen's glow: a slow uneven flicker while it waits, static while it plays.
		var base := 0.75 if not watched else (0.95 if playing else 0.0)
		_light.energy = base * (0.88 + 0.12 * sin(_t * 7.3) * sin(_t * 2.1)) if base > 0.0 else 0.0
		if rec_on:
			_rec_light.energy = 0.7 if fmod(_t, 1.0) < 0.6 else 0.12
		if int(_t * 8.0) != int((_t - delta) * 8.0):
			queue_redraw()
	if after_t < 0.0 or after_step == "done" or after_step.begins_with("skipped"):
		return
	after_t += delta
	if after_step == "" and after_t >= REC_AT:
		# By itself. A tiny beep. Never explained.
		after_step = "rec"
		rec_on = true
		AudioDirector.play_at("cam_beep", global_position + Vector2(0, SHELF_Y), -9.0, 0.0, 420.0)
		queue_redraw()
	elif after_step == "rec" and after_t >= CREAK_AT:
		after_step = _send_it()
		if level != null:
			level.bar_room(room_id, false)
		if after_step == "creak":
			GameState.mark_encounter("tape", "tape", 60.0)
	elif after_step == "creak" and after_t >= CREAK_AT + CREAK_LEAD + 0.1:
		after_step = "done"


## The door creaks: it's coming. Where you are: this room's door if you're
## still in here; if you've already gone, the door of the room you're in that's
## furthest from you. Never if it's already after you, or you're dying.
func _send_it() -> String:
	var t = level.thing if level != null else null
	var p = GameState.player
	if t == null or not is_instance_valid(t) or p == null:
		return "skipped: no Thing"
	var main = get_tree().current_scene
	if main != null and main.get("_dying") == true:
		return "skipped: you're dying"
	if t.is_hunting() or t.following_door() != null or t.puppet:
		return "skipped: it's already busy"
	var here := str(level.section_at(p.global_position).get("id", ""))
	if here == "":
		return "skipped: you're between rooms"
	if str(level.section_at(t.global_position).get("id", "")) == here and t.visible:
		t._start_search(p.global_position, "came after the tape")
		return "creak"
	var best = null
	for d in level.doors_in(here):
		if d.is_locked() or level.back_door(d.target) == null:
			continue
		if best == null or absf(d.global_position.x - p.global_position.x) > absf(best.global_position.x - p.global_position.x):
			best = d
	if best == null:
		return "skipped: no door in %s" % here
	var at: Vector2 = global_position if here == room_id else p.global_position
	t.tape_visit(best, CREAK_LEAD, at)
	return "creak"


# ------------------------------------------------------------------ the trail

## Where you've been (zones 1-2) and the spots you hid in: what the tape shows.
func _track() -> void:
	var p = GameState.player
	if p == null or level == null:
		return
	if p.is_hidden and p.hiding_spot != null and p.hiding_spot != _last_spot:
		_last_spot = p.hiding_spot
		hides_used.append({"sec": str(level.section_at(p.hiding_spot.global_position + Vector2(0, -8)).get("id", "")),
				"kind": str(p.hiding_spot.kind)})
	elif not p.is_hidden:
		_last_spot = null
	if Engine.get_process_frames() % 10 != 0:
		return
	var sec := str(level.section_at(p.global_position).get("id", ""))
	if sec == "" and p.global_position.y < 300.0 and p.global_position.x < 64 * 16:
		sec = "shop"
	if sec != _last_sec:
		_last_sec = sec
		if sec != "" and not trail.has(sec):
			trail[sec] = Time.get_unix_time_from_system()


## One line for F3.
func debug_line() -> String:
	var st := "ready"
	if dead:
		st = "dead prop (watched before the reload)"
	elif playing and _view != null and is_instance_valid(_view):
		st = "PLAYING " + _view.debug_line()
	elif watched:
		st = "watched (%s at %.1f s)" % ["saw it all" if completed else "stopped", stopped_at]
	elif gate() != "":
		st = "locked: " + gate()
	var aft := ""
	if after_t >= 0.0 and not dead:
		aft = "  after +%.1f s: %s%s" % [after_t, after_step if after_step != "" else "waiting", "  REC on" if rec_on else ""]
	var barred := ""
	if level != null and not level.barred_doors.is_empty():
		barred = "  room barred to it: %s" % ", ".join(level.barred_doors.keys())
	var hid := "none" if hides_used.is_empty() else ", ".join(hides_used.map(func(h): return "%s %s" % [h.kind, h.sec]))
	return "TAPE (%s): %s%s%s\n  trail: %s  hid in: %s" % [room_id, st, aft, barred, ", ".join(trail.keys()), hid]


# ---------------------------------------------------------------------- draw

func _draw() -> void:
	var y := SHELF_Y
	# The shelf: a plank on two brackets.
	draw_rect(Rect2(-13, y, 26, 3), Color(0.26, 0.18, 0.11))
	draw_rect(Rect2(-13, y, 26, 1), Color(0.38, 0.27, 0.16))
	draw_rect(Rect2(-13, y + 3, 26, 1), Color(0.10, 0.07, 0.05))
	for bx in [-9.0, 8.0]:
		draw_line(Vector2(bx, y + 3), Vector2(bx, y + 9), Color(0.20, 0.20, 0.21), 1.0)
		draw_line(Vector2(bx, y + 9), Vector2(bx + (3.0 if bx < 0.0 else -3.0), y + 3), Color(0.20, 0.20, 0.21), 1.0)
	# The camcorder, in profile, lens to the left (at the door).
	var body := Color(0.13, 0.13, 0.14)
	draw_rect(Rect2(-6, y - 7, 11, 7), body)                          # body
	draw_rect(Rect2(-6, y - 7, 11, 1), Color(0.24, 0.24, 0.25))       # top edge
	draw_rect(Rect2(-10, y - 6, 4, 4), Color(0.09, 0.09, 0.10))       # lens barrel
	draw_rect(Rect2(-11, y - 6, 1, 4), Color(0.20, 0.21, 0.24))       # the glass
	draw_rect(Rect2(-2, y - 9, 5, 2), body)                           # handle strap
	draw_rect(Rect2(-6, y - 1, 11, 1), Color(0.05, 0.05, 0.05))
	# The flip-out screen, open towards you.
	var scr := Rect2(5, y - 7, 4, 4)
	draw_rect(Rect2(5, y - 8, 5, 6), Color(0.07, 0.07, 0.08))
	if dead or (watched and not playing):
		draw_rect(scr, Color(0.05, 0.06, 0.07))
	elif playing:
		# Static on the little screen.
		for i in 4:
			for j in 4:
				var v := randf_range(0.25, 0.85)
				draw_rect(Rect2(scr.position + Vector2(i, j), Vector2.ONE), Color(v * 0.8, v * 0.9, v))
	else:
		var f := 0.85 + 0.15 * sin(_t * 7.3)
		draw_rect(scr, Color(0.42 * f, 0.58 * f, 0.78 * f))
		draw_rect(Rect2(scr.position + Vector2(0, 1 + int(_t * 6.0) % 3), Vector2(4, 1)), Color(0.62, 0.74, 0.9))
	# REC: the tally lamp on the top front (2x2: one pixel was lost at 640x360).
	if rec_on and fmod(_t, 1.0) < 0.6:
		draw_rect(Rect2(-5, y - 9, 2, 2), Color(1.0, 0.15, 0.1))
		draw_rect(Rect2(-5, y - 9, 1, 1), Color(1.0, 0.55, 0.45))
	else:
		draw_rect(Rect2(-5, y - 9, 2, 2), Color(0.22, 0.06, 0.05))

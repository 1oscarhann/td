class_name Descent
extends Node
## The descent after Act 0: return trips, the stairs that get longer, the
## sections that shouldn't connect, zone 3's lies, zone 4's climax and the end.
##
## Return trips (design doc: "between trips into the basement, the player
## sometimes comes back up, and the shop is slightly different each time"):
##   an up-stair deeper down -> you come out at the top of the storeroom stairs
##   -> the shop has changed, the CCTV man has moved -> back down the main
##   stairs (longer every time) to the basement landing, which has changed too
##   -> the door there that was sealed now stands ajar ("deeper"), onto the
##   NEXT section, not where you left. Endless is a feeling, not a system.
## Three trips (open question: 2, 3 or 4 -> 3): after zone 2, mid zone 3, end
## of zone 3. Then zone 4 and the ending.

signal ending_started

const ENDING_SCENE := "res://scenes/ending/ending.tscn"

var level            # TestLevel (duck typed to avoid a cyclic class reference)
var main_stairs: Stairs
var resume_points: Dictionary = {}   # trip -> {pos, zone, thing_pos, thing_active}
## Hotfix 2: the basement door that slams behind you on the way back down, and
## where each trip back up comes out (trip -> ReturnRoute).
var basement_door = null
var return_routes: Dictionary = {}
const SLAM_DEPTH := 40.0
var _pending := -1                    # trip whose resume point the main stairs lead to
var _busy := false
var _max_x := 0.0
var _said_lie := false


func setup(lvl, stairs: Stairs) -> void:
	level = lvl
	main_stairs = stairs
	main_stairs.reached_bottom.connect(_on_main_bottom)


func register_upstairs(s: Stairs) -> void:
	s.exited_up.connect(_on_exited_up)


func _process(_delta: float) -> void:
	var p = GameState.player
	if p == null:
		return
	var thing: WedgedThing = level.thing
	if GameState.zone == 4:
		_max_x = maxf(_max_x, p.global_position.x)
	# Going back down: a few steps down, the door slams shut behind you.
	if basement_door != null:
		main_stairs.top_blocked = basement_door.locked
		if basement_door.armed and not basement_door.locked and p.climbing and p._stairs == main_stairs \
				and p.global_position.y > main_stairs.top_y + SLAM_DEPTH:
			basement_door.slam(GameState.trips >= 3)
			# (A death from here on starts at the bottom of the stairs, never in
			# the shop with the door locked.)
			GameState.set_checkpoint(Vector2(main_stairs.center_x, main_stairs.bottom_y))


# ------------------------------------------------------------------ return trips

func _on_exited_up(s: Stairs) -> void:
	if _busy or s.trip != GameState.trips + 1:
		return
	_busy = true
	var ui = level.get_tree().current_scene.get_node("UI")
	await ui.fade_to(1.0, 0.5).finished
	if level._interrupted():
		_busy = false                     # died / restarted on the way up
		return
	GameState.trips = s.trip
	var p = GameState.player
	p.stop_climbing()
	# You don't come back up the stairs you went down: somewhere else in the
	# shop (a hatch, a ladder behind the counter, the freezer).
	var rr = return_routes.get(s.trip)
	var arrive := Vector2(main_stairs.center_x, main_stairs.top_y)
	if rr != null:
		arrive = rr.global_position + Vector2(14, 0)
		rr.come_out()
	p.global_position = arrive
	p.velocity = Vector2.ZERO
	p.snap_camera()
	GameState.set_zone(0 if arrive.x < 25 * 16 else 1)
	if basement_door != null:
		basement_door.reopen()                      # open again: the only way on
	GameState.set_checkpoint(p.global_position)
	main_stairs.extra_loops = s.trip * 4
	_pending = s.trip
	if GameState.thing_stalking and resume_points.has(s.trip) and bool(resume_points[s.trip].thing_active):
		# It never sleeps: it's already down there, ahead of you, waiting.
		var r0: Dictionary = resume_points[s.trip]
		level.thing.relocate(r0.thing_pos, true, 0.01)
	elif GameState.thing_stalking and resume_points.has(s.trip):
		# Zone 4 (no hiding spots, one long corridor of rooms): it isn't down
		# there yet. The climax brings it in from behind you.
		level.thing.stalking = false
		level.thing.relocate(resume_points[s.trip].thing_pos, false)
	else:
		level.thing.relocate(level.thing.global_position + Vector2(0, 0), false)
	level.apply_shop_changes(s.trip)
	await ui.fade_to(0.0, 1.2).finished
	if level._interrupted():
		_busy = false
		return
	if s.trip == 1:
		Narrator.say("you_left_the_door_open")
	_busy = false


func _on_main_bottom(_s: Stairs) -> void:
	pass


## Through the "deeper" door on the basement landing: it rattles (sealed)
## until a return trip has opened it, then it leads out onto that trip's section.
func can_go_deeper() -> bool:
	return not _busy and _pending >= 0 and resume_points.has(_pending)


func go_deeper() -> void:
	if not can_go_deeper():
		return
	_busy = true
	AudioDirector.play_at("creak", GameState.player.global_position, -8.0, 0.1, 420.0, 0.85)
	var r: Dictionary = resume_points[_pending]
	var ui = level.get_tree().current_scene.get_node("UI")
	await ui.fade_to(1.0, 0.35).finished
	if level._interrupted():
		_busy = false                     # (the door still leads there afterwards)
		return
	_pending = -1
	var p = GameState.player
	p.stop_climbing()
	p.global_position = r.pos
	p.velocity = Vector2.ZERO
	p.snap_camera()
	GameState.set_zone(r.zone)
	GameState.set_checkpoint(r.pos)
	_max_x = r.pos.x
	if not level.thing.stalking:
		level.thing.relocate(r.thing_pos, r.thing_active, 5.0)
	await ui.fade_to(0.0, 0.8).finished
	if level._interrupted():
		_busy = false
		return
	if GameState.trips == 1:
		Narrator.say("how_many_stairs")
	# (Zone 4 used to open with T "it's warm down here". The title drop is
	# the ending's now: W starts it, T finishes it.)
	_busy = false


# ----------------------------------------------------------------- zone 4 beats

func on_event(event_name: String) -> void:
	var thing: WedgedThing = level.thing
	match event_name:
		"climax":
			AudioDirector.hush_drone(3.0)
			# The final chase: it comes from behind, in a space that's closing.
			# It wakes already hunting you.
			# It comes through the door behind you (never into the rock).
			var pp: Vector2 = GameState.player.global_position
			var sec: Dictionary = level.section_at(pp)
			var sx := pp.x - 260.0
			if not sec.is_empty():
				sx = maxf(sx, float(sec.x0) * 16.0 + 24.0)
			thing.relocate(Vector2(sx, pp.y), true, 0.5, true)
			# 1.2x its usual pace (from its base speed: a re-run after a death
			# mustn't compound it).
			if not thing.has_meta("base_chase_speed"):
				thing.set_meta("base_chase_speed", thing.chase_speed)
			thing.chase_speed = float(thing.get_meta("base_chase_speed")) * 1.2
			# In the Squeeze the folds would hide you from it; in here it
			# feels you through the walls (Build 0.5).
			thing.relentless = true
		"last_stretch":
			# Creatures stop chasing you. No explanation. And you start to change.
			thing.relentless = false
			thing.stop_chasing()
			GameState.changed = true
		"never_was":
			await level.get_tree().create_timer(5.0, false).timeout
			Narrator.say("there_never_was")
		"ending":
			_start_ending()


func _start_ending() -> void:
	if _busy:
		return
	_busy = true
	var p = GameState.player
	p.input_locked = true
	ending_started.emit()
	# The walls close. The last line is the first line.
	await level.get_tree().create_timer(2.5, false).timeout
	Narrator.say("alone_tonight_last")
	await level.get_tree().create_timer(4.0, false).timeout
	var ui = level.get_tree().current_scene.get_node("UI")
	ui.cut_to_black()
	AudioDirector.play_ui("caught", 0.0)
	await level.get_tree().create_timer(3.0, false).timeout
	level.get_tree().change_scene_to_file(ENDING_SCENE)

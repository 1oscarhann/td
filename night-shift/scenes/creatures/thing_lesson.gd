extends WedgedThing
## Zone 2 (Z2-4): the hiding lesson. Once, scripted, the Thing comes through the
## room slowly, NOT hunting, and teaches you to hide. Safe: it never grabs you.
##
##   1. You come in; a hiding spot (the tarp) is right next to you.
##   2. WARNING, ~6 s: from behind the far door, its taps and the drag, getting
##      louder. Everything else goes quiet. The voice says "hide".
##   3. The far door creaks open and it walks out, slowly, across the room
##      towards the other door.
##   4a. You're hidden and holding your breath: it walks right over you and
##       leaves through the other door.
##   4b. You're hidden but it can hear you breathing (it's right on you): it
##       stops and sniffs at you until you hold your breath (6 s max), then goes
##       on. (It still never pulls you out: this is the lesson.)
##   4c. You're not hidden: it notices you (sting, head snap) and chases you,
##       but only to the door. Go through any door and it stops there, sniffs,
##       gives up and goes back the way it came. If you never run, it stops
##       short of you with a scream and leaves. This one time.
##
## Not in the "creatures" group's resets: a death mid-lesson ends it.

@export var trigger_x := 0.0      # starts when you pass this, inside its room
@export var from_door := ""       # it comes in through this door...
@export var exit_door := ""       # ...and leaves through this one

const WARN_TIME := 6.0
const WALK_SPEED := 22.0
const LESSON_CHASE_SPEED := 62.0  # a bit slower than you can run
const NOTICE_RANGE := 70.0        # out in the open this close: it sees you
const LISTEN_MAX := 6.0

enum Step { WAIT, WARN, WALK, LISTEN, NOTICED_YOU, CHASE_YOU, GIVE_UP, LEAVING, DONE }
const STEP_WORDS := ["waiting for you", "warning (taps and the drag behind the door)", "walking through, not hunting",
		"stopped, sniffing: it can hear you breathing", "noticed you", "chasing you to the door",
		"giving up at the door", "leaving", "done"]

# (`level` is the WedgedThing's: the level sets it.)
var _out_door: Node2D = null      # ducking into this door, on its way out
var step := Step.WAIT
var outcome := ""                 # what happened, in plain words (F3, the bot, the tests)
var _step_t := 0.0
var _tap_t := 0.0
var _room_id := ""
var _from: Node2D
var _exit: Node2D
var _leave_by: Node2D
var _player_last_x := 0.0
var _quiet_t := 0.0
var _passed_over := false
var _door_opened := false
var _listened := false            # it only stops to listen once
var _arrived_t := -1.0


func _ready() -> void:
	super._ready()
	remove_from_group("creatures")
	add_to_group("thing_lesson")
	puppet = true
	_active = true
	state = State.PATROL
	speed_override = 0.0
	visible = false


## A death mid-lesson (something else got you): it's over.
func reset() -> void:
	if step != Step.WAIT and step != Step.DONE:
		_finish()


## Is it doing something right now (the bot and F3 ask)?
func is_running() -> bool:
	return step != Step.WAIT and step != Step.DONE


func debug_line() -> String:
	return "HIDING LESSON: %s%s" % [STEP_WORDS[step], (" (" + outcome + ")") if outcome != "" else ""]


func _physics_process(delta: float) -> void:
	_t += delta
	_state_time += delta
	_step_t += delta
	var p = GameState.player
	if p == null or level == null or step == Step.DONE:
		return
	if _out_door != null:
		# Ducking out through the door: head first, the body folding after.
		_update_duck(delta)
		_update_legs(delta)
		_redraw()
		if not is_ducking():
			_really_finish()
		return
	if step == Step.WAIT:
		_wait(p)
		return
	if step == Step.WARN:
		_warn(delta)
		return
	if not _moving:
		_refresh_space()
	var in_room := _in_room(p)
	if in_room:
		_player_last_x = p.global_position.x
	_perceived = _hears(p) or _sees(p)
	match step:
		Step.WALK:
			_walk(p, in_room)
		Step.LISTEN:
			_listen(delta, p, in_room)
		Step.NOTICED_YOU:
			target_x = global_position.x
			if _step_t >= notice_time:
				_to(Step.CHASE_YOU)
				_enter(State.CHASE)
				speed_override = LESSON_CHASE_SPEED
		Step.CHASE_YOU:
			_chase_you(p, in_room)
		Step.GIVE_UP:
			_give_up(delta)
		Step.LEAVING:
			target_x = _leave_by.global_position.x
			if absf(target_x - global_position.x) < 3.0 or _blocked:
				_finish(true)
				return
	_update_duck(delta)
	if is_ducking():
		target_x = global_position.x
	_update_glint(delta)
	_update_twitch(delta)
	_move(delta)
	_update_legs(delta)
	_update_audio(delta)
	_redraw()


func _to(s: Step) -> void:
	step = s
	_step_t = 0.0


func _in_room(p: Node2D) -> bool:
	return str(level.section_at(p.global_position).get("id", "")) == _room_id


func _wait(p: Node2D) -> void:
	visible = false
	if _room_id == "":
		_room_id = str(level.section_at(global_position).get("id", ""))
		_from = level.back_door(from_door)
		_exit = level.back_door(exit_door)
	if _from == null or _exit == null:
		return
	if _in_room(p) and p.global_position.x >= trigger_x:
		_begin()


func _begin() -> void:
	_to(Step.WARN)
	GameState.mark_encounter("thing_lesson", "thing_lesson", 1e9)
	if GameState.pacing != null:
		GameState.pacing.hush(WARN_TIME + 6.0, false)
	# Behind the far door, out of sight.
	global_position = _from.global_position
	floor_y = global_position.y
	_refresh_space()
	_init_legs()
	_tap_t = 0.4


## Behind the door: taps and the drag, louder and louder. "hide".
func _warn(delta: float) -> void:
	var k := clampf(_step_t / WARN_TIME, 0.0, 1.0)
	scrape.volume_db = lerpf(-26.0, -6.0, k)
	scrape.pitch_scale = 0.75
	_tap_t -= delta
	if _tap_t <= 0.0:
		_tap_t = lerpf(1.1, 0.45, k) * randf_range(0.8, 1.2)
		AudioDirector.play_at("tap", _from.global_position + Vector2(randf_range(-8.0, 8.0), 0), lerpf(-16.0, -7.0, k), 0.2, 520.0)
	if _step_t >= 1.0 and outcome == "":
		outcome = "warned"
		Narrator.say("hide")
	if _step_t >= WARN_TIME - 0.5 and not _door_opened:
		_door_opened = true
		_from.swing_open()
	if _step_t >= WARN_TIME:
		_to(Step.WALK)
		visible = true
		duck_out()                                # out of the doorway, head first
		_enter(State.PATROL)
		speed_override = WALK_SPEED
		target_x = _exit.global_position.x
		outcome = ""


## Not hunting. Across the room to the other door.
func _walk(p, in_room: bool) -> void:
	target_x = _exit.global_position.x
	var dx: float = absf(p.global_position.x - global_position.x)
	if in_room and not p.is_hidden:
		if _perceived or dx < NOTICE_RANGE:
			_notice_you(p)
			return
	elif in_room and p.is_hidden:
		if dx < 14.0:
			_passed_over = true
		if _hears(p) and not _listened:
			# Right on top of you and it can hear you breathing: it stops.
			_listened = true
			_to(Step.LISTEN)
			_enter(State.SEARCH)
			speed_override = 0.0
			_quiet_t = 0.0
			outcome = "heard you breathing, stopped over you"
			return
	if absf(target_x - global_position.x) < 3.0 or _blocked:
		if outcome == "":
			outcome = "walked right over you" if _passed_over else "walked through"
		_leave_by = _exit
		_finish(true)


## It heard you breathing. It sniffs at you until you're quiet for a second.
func _listen(delta: float, p, in_room: bool) -> void:
	target_x = global_position.x
	_look_target = signf(p.global_position.x - global_position.x) * 0.5
	_look_timer = 0.5
	_quiet_t = _quiet_t + delta if not (in_room and _hears(p)) else 0.0
	if _quiet_t >= 1.0 or _step_t >= LISTEN_MAX or not p.is_hidden:
		if not p.is_hidden and in_room:
			_notice_you(p)
			return
		outcome = "heard you breathing, sniffed, moved on" if _quiet_t >= 1.0 else "heard you breathing, gave up after 6 s"
		_to(Step.WALK)
		_enter(State.PATROL)
		speed_override = WALK_SPEED


## Out in the open: it sees you. The sting, the head snaps round.
func _notice_you(p) -> void:
	outcome = "noticed you in the open"
	_to(Step.NOTICED_YOU)
	_enter(State.NOTICED)
	speed_override = 0.0
	_set_last_known(p.global_position)
	if absf(p.global_position.x - global_position.x) > 2.0:
		dir = 1 if p.global_position.x > global_position.x else -1
	_snap_target = _head_target_angle()
	_snap_frames = 2
	if _chest_dyn != null:
		_chest_dyn.kick(Vector2(0, -70.0 * K))
		_pelvis_dyn.kick(Vector2(0, -25.0 * K))
	AudioDirector.hush_drone(0.8)
	AudioDirector.play_at("notice", _center(), 0.0, 0.04, 700.0)
	AudioDirector.sting(-6.0)
	p.shake(2.0, 0.3)


## Only as far as the door. Through any door and it gives up.
func _chase_you(p, in_room: bool) -> void:
	if not in_room:
		# You went through a door: which one (the nearest to where you were).
		var best: Node2D = null
		for d: BackDoor in level._back_doors.values():
			if str(level.section_at(d.global_position).get("id", "")) != _room_id:
				continue
			if best == null or absf(d.global_position.x - _player_last_x) < absf(best.global_position.x - _player_last_x):
				best = d
		outcome = "chased you to the door, gave up"
		_give_up_at(best.global_position.x if best != null else global_position.x, best)
		return
	_set_last_known(p.global_position)
	target_x = p.global_position.x
	if p.is_hidden:
		outcome = "watched you hide, sniffed, gave up"
		_give_up_at(p.global_position.x, null)
		return
	if absf(p.global_position.x - global_position.x) < 22.0:
		# You didn't run. It stops dead, screams in your face, and leaves.
		outcome = "caught up with you, screamed, left"
		AudioDirector.play_at("notice", _center(), 2.0, 0.04, 700.0)
		p.shake(4.0, 0.5)
		_give_up_at(global_position.x, null)


func _give_up_at(x: float, door: Node2D) -> void:
	_to(Step.GIVE_UP)
	_arrived_t = -1.0
	_enter(State.SEARCH)
	speed_override = search_speed
	target_x = x - signf(x - global_position.x) * 10.0 if door != null else global_position.x
	# Back the way it came (or the other door, if that's the one you took).
	_leave_by = _from if door != _from else _exit


func _give_up(_delta: float) -> void:
	if _arrived_t < 0.0:
		if absf(target_x - global_position.x) > 3.0 and not _blocked and _step_t < 6.0:
			return
		_arrived_t = _step_t
	# At the door: a sniff, then it loses interest.
	target_x = global_position.x
	if _step_t - _arrived_t >= 1.5:
		_to(Step.LEAVING)
		_enter(State.PATROL)
		speed_override = WALK_SPEED * 1.6


## Out through a door (it creaks open, it's gone), or just gone.
func _finish(through_door := false) -> void:
	if through_door and _leave_by != null and is_instance_valid(_leave_by) and _out_door == null:
		_out_door = _leave_by
		_leave_by.swing_open()
		duck_in()
		target_x = global_position.x
		return
	_really_finish()


## Gone. From here on the real Thing is loose: it starts in the room beyond
## the door it left by.
func _really_finish() -> void:
	var gone_by := _out_door if _out_door != null else _leave_by
	_out_door = null
	if level != null and level.thing != null and is_instance_valid(level.thing) and not level.thing.stalking:
		var beyond = level.back_door(gone_by.target) if gone_by != null and gone_by.get("target") != null else null
		var at: Vector2 = beyond.global_position if beyond != null else global_position
		level.thing.start_stalking(at)
		if GameState.long_creak == 0:
			GameState.long_creak = 1              # its first door after you: a long, slow creak
	_finish_quiet()


func _finish_quiet() -> void:
	step = Step.DONE
	visible = false
	scrape.volume_db = -60.0
	_breath.volume_db = -60.0
	_glint.visible = false
	set_physics_process(false)

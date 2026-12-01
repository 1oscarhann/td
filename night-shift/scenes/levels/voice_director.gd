class_name VoiceDirector
extends Node
## The voice's triggers that aren't a single event somewhere: things it
## notices about what's happening and what you've been doing. (One-off events
## call Narrator.say() where they happen.) See data/narrator_lines.json.
##
## The two voices (never explained in game): W, the worker who had this shift
## before you, tired and kind and trying to help; T, the Thing, imitating the
## worker to lie to you. The voice isn't a tutorial: signs and the level teach.
##
## Watches:
##  zone 1  used_to_dripping: 60 s in zone 1 with nothing happening
##          fuse_box_downstairs: reaching the boarded panel
##  zone 2  hold_it: hidden and holding your breath in the lesson, it right over you
##          walks_past: the lesson's over and you'd hidden
##          its_started: the Thing's loose for good (after the lesson)
##  zone 3+ it_can_see_you (W, once): it notices you while it's behind you or
##            off screen. Only on a real notice: never a false alarm.
##          its_gone (T): it's close, but you've lost sight of it
##          come_out_now (T, cut off by W "don't"): you're hidden and it's
##            still in the room
##          remembers_where_you_hide: the same kind of spot 3+ times
##  zone 4  blend: "we're nearly there" starts the two voices running together
##  reactive (at most REACTIVE_MAX a playthrough):
##          not_that_one_again (died to a Lure: at the next real light),
##          like_it_under_there (under shelves 2+ times), been_here_a_while
##          (still 40+ s), why_running (running half the time), stop_checking
##          (the CCTV 4+ times), again (T: died twice in the same spot)

const REACTIVE_MAX := 4

var level = null
var _zone1_t := 0.0
var _under_t := 0.0                # underground, for the running fraction
var _run_t := 0.0
var _hide_kinds := {}
var _deaths: Array = []            # positions
var _lure_death := false
var _was_stalking := false
var _lesson = null
var _thing_seen_t := -100.0        # when the Thing was last on screen
var _hidden_t := 0.0
var _t := 0.0
var _reactive_said := 0


func _ready() -> void:
	GameState.player_hiding.connect(_on_hiding)
	GameState.player_caught.connect(_on_caught)
	Narrator.line_started.connect(_on_line)
	Narrator.armed_provider = armed


func _exit_tree() -> void:
	if Narrator.armed_provider.is_valid() and Narrator.armed_provider.get_object() == self:
		Narrator.armed_provider = Callable()


func _process(delta: float) -> void:
	_t += delta
	var p = GameState.player
	if p == null or level == null:
		return
	var z := GameState.zone
	# ---- zone 1
	if z == 1:
		_zone1_t += delta
		if _zone1_t >= 60.0 and level.pacing != null and level.pacing.seconds_since_encounter() >= 60.0:
			Narrator.say("used_to_dripping")
		var panel = level.panel
		if panel != null and is_instance_valid(panel) and panel.boards_left > 0 \
				and absf(panel.global_position.x - p.global_position.x) < 70.0 \
				and absf(panel.global_position.y - p.global_position.y) < 60.0:
			Narrator.say("fuse_box_downstairs")
	if z >= 1:
		_under_t += delta
		if p.running:
			_run_t += delta
	# ---- zone 2: the hiding lesson
	if _lesson == null:
		for n in get_tree().get_nodes_in_group("thing_lesson"):
			_lesson = n
	if _lesson != null and is_instance_valid(_lesson):
		if _lesson.is_running() and p.is_hidden and p.holding_breath and _lesson.visible \
				and absf(_lesson.global_position.x - p.global_position.x) < 30.0:
			Narrator.say("hold_it")
		if _lesson.step == _lesson.Step.DONE and _lesson.outcome != "" and not Narrator.has_played("walks_past") \
				and (_lesson.outcome.begins_with("walked") or _lesson.outcome.begins_with("heard you breathing")):
			Narrator.say("walks_past")
	if GameState.thing_stalking and not _was_stalking:
		Narrator.say("its_started")
	_was_stalking = GameState.thing_stalking
	var bt := _blend_target()
	if not is_equal_approx(Narrator.blend, bt):
		Narrator.blend = bt
	# ---- zone 3+: the Thing
	var thing = level.thing
	if z >= 3 and thing != null and is_instance_valid(thing) and thing.state != WedgedThing.State.DORMANT and not thing.puppet:
		var d: float = thing.global_position.distance_to(p.global_position)
		var on_screen: bool = thing.visible and _on_screen(thing.global_position + Vector2(0, -30))
		if on_screen:
			_thing_seen_t = _t
		elif d < 260.0 and _t - _thing_seen_t < 5.0 and _t - _thing_seen_t > 0.5 \
				and (thing.state == WedgedThing.State.CHASE or thing.state == WedgedThing.State.SEARCH or thing.following_door() != null):
			Narrator.say("its_gone")              # T: it isn't
		if p.is_hidden:
			_hidden_t += delta
			if _hidden_t > 2.0 and thing.following_door() == null and _same_room(thing.global_position, p.global_position):
				Narrator.say("come_out_now")      # T, and W cuts it off
		else:
			_hidden_t = 0.0
	# ---- reactive
	if _reactive_said < REACTIVE_MAX:
		if p.idle_time >= 40.0 and z >= 1:
			_reactive("been_here_a_while")
		if _under_t > 90.0 and _run_t / _under_t >= 0.5:
			_reactive("why_running")
		var cctv = get_tree().get_first_node_in_group("cctv_view")
		if cctv != null and int(cctv.get("check_count")) >= 4:
			_reactive("stop_checking")
		if _lure_death and _near_real_light(p.global_position):
			_reactive("not_that_one_again")


func _reactive(id: String) -> void:
	if _reactive_said < REACTIVE_MAX:
		Narrator.say(id)


## The Thing noticed you (WedgedThing.noticed). Once, in zone 3+, only if it
## noticed you while it was behind you or off screen.
func on_thing_noticed(thing, _at: Vector2) -> void:
	var p = GameState.player
	if p == null or GameState.zone < 3 or Narrator.has_played("it_can_see_you"):
		return
	var behind: bool = signf(thing.global_position.x - p.global_position.x) == -float(p.facing)
	if behind or not _on_screen(thing.global_position + Vector2(0, -30)):
		Narrator.say("it_can_see_you")


func _on_hiding(spot) -> void:
	var k: String = spot.kind
	_hide_kinds[k] = int(_hide_kinds.get(k, 0)) + 1
	if GameState.zone >= 3 and int(_hide_kinds[k]) >= 3:
		Narrator.say("remembers_where_you_hide")
	if k == "shelf" and int(_hide_kinds[k]) >= 2:
		_reactive("like_it_under_there")


func _on_caught(by) -> void:
	var p = GameState.player
	if p == null:
		return
	var at: Vector2 = p.global_position
	for d in _deaths:
		if (d as Vector2).distance_to(at) < 96.0:
			_reactive("again")                    # T
			break
	_deaths.append(at)
	if by is Lure:
		_lure_death = true


func _on_line(id: String, _text: String) -> void:
	if bool(Narrator._lines.get(id, {}).get("reactive", false)):
		_reactive_said += 1
	if id == "not_that_one_again":
		_lure_death = false


## Zone 4: the first "we" starts the two voices running together; by the end
## they're one. (From what's been said, so a savestate load gets it right.)
func _blend_target() -> float:
	if Narrator.has_played("there_never_was") or Narrator.has_played("alone_tonight_last"):
		return 1.0
	if Narrator.has_played("there_isnt"):
		return 0.8
	if Narrator.has_played("were_nearly_there"):
		return 0.5
	return 0.0


## F3: the lines whose triggers are live right now (not said yet, and the
## situation could set them off).
func armed() -> Array:
	var out := []
	var z := GameState.zone
	var add := func(id: String, cond: bool):
		if cond and not Narrator.has_played(id):
			out.append(id)
	add.call("used_to_dripping", z == 1)
	add.call("fuse_box_downstairs", z == 1 and level != null and level.panel != null and level.panel.boards_left > 0)
	add.call("hold_it", _lesson != null and is_instance_valid(_lesson) and _lesson.is_running())
	add.call("walks_past", _lesson != null and is_instance_valid(_lesson) and _lesson.is_running())
	add.call("its_started", not GameState.thing_stalking)
	add.call("it_can_see_you", z >= 3)
	add.call("its_gone", z >= 3)
	add.call("come_out_now", z >= 3)
	add.call("remembers_where_you_hide", z >= 3)
	if _reactive_said < REACTIVE_MAX:
		add.call("been_here_a_while", z >= 1)
		add.call("why_running", z >= 1)
		add.call("stop_checking", true)
		add.call("like_it_under_there", true)
		add.call("again", true)
		add.call("not_that_one_again", _lure_death)
	if _reactive_said >= REACTIVE_MAX:
		out.append("(reactive: %d said, no more)" % _reactive_said)
	return out


func _on_screen(pos: Vector2) -> bool:
	var vp := get_viewport()
	var rect := Rect2(Vector2.ZERO, vp.get_visible_rect().size)
	var sp: Vector2 = vp.get_canvas_transform() * pos
	return rect.has_point(sp)


func _same_room(a: Vector2, b: Vector2) -> bool:
	return str(level.section_at(a).get("id", "?")) == str(level.section_at(b).get("id", "!"))


## A working light (the real ones, not a Lure) close by and on.
func _near_real_light(pos: Vector2) -> bool:
	for wl in level._worklights.values():
		if is_instance_valid(wl) and wl.get("powered") != false and wl.global_position.distance_to(pos) < 140.0:
			return true
	return false

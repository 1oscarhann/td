class_name FloodDirector
extends Node
## The flooded section's set piece (round 2, phase 4) and its voice, deaths
## and stats (phase 5).
##
## BEATS
##  1 Teaching (no text): you're standing on the Edge (dry). A rat swims out
##    across the Pool. Far out, the wet click... and the first ring crosses the
##    water. W "don't move. don't fucking move". The ring reaches the rat,
##    still swimming: a wake rushes at it and it's pulled under. A few seconds
##    later the door behind you creaks: the Thing is coming through (it won't
##    follow you into the water). Once.
##  2 The first crossing: calm, the rhythm a little slower, shelves to rest on.
##  3 Mid-pool: the torch flickers. (The rhythm stays steady: it only quickens
##    in the Channel, once you've stood through LEARNED_RINGS rings.)
##  4 The lever (Pump Room): hold E 3 s. Pulling is loud: it hunts you. Let go
##    and freeze when a ring is coming; the pull is kept.
##  5 The Channel: chest deep, slow, narrow. The pings come from BEHIND you,
##    closer and closer. T "you're nearly there" (when it's close), struck
##    through, W "don't stop".
##  6 The Far Side: you climb out. Silence. One last ping behind you... then
##    the Thing's taps, somewhere ahead (it found another way round).
## VOICE: W "don't move. don't fucking move" (the teaching ping), W "it can wait
## longer than you" (still in the water through 3+ rings), T "you're nearly
## there" -> W "don't stop" (the Channel), W "you moved" (died in the water
## twice; a reactive line).
## DEATHS: never a clean reset. After a death in the water a floating box has
## moved, or the vest has drifted somewhere new.
## STATS (GameState): time in the water, rings survived, times caught moving,
## deaths here.

var level = null
var flood = null
var creature = null

var taught := false
var thing_came := false
var mid_reached := false
var channel_started := false
var far_side_done := false
var _teach_t := -1.0
var _far_t := -1.0
var _still_streak := 0
var _channel_gap := 260.0
## The teaching rat (a Flood critter).
var rat = null


func _ready() -> void:
	GameState.player_caught.connect(_on_caught)


func setup() -> void:
	if creature != null:
		creature.ring_reached_player.connect(_on_ring)
	if level != null and level._flood_lever != null:
		level._flood_lever.pulling.connect(func(on: bool):
			if creature != null:
				creature.on_lever(on))


func _x(sid: String, c: float) -> float:
	for s in level.SECTIONS:
		if s.id == sid:
			return (float(s.x0) + c + 0.5) * 16.0
	return 0.0


func _process(delta: float) -> void:
	var p = GameState.player
	if p == null or level == null or flood == null or creature == null:
		return
	if not flood.in_flood(p.global_position):
		return
	var px: float = p.global_position.x
	var sid := str(level.section_at(p.global_position).get("id", ""))
	if p.depth_class >= 2:
		GameState.flood_water_time += delta
	# 1) Teaching: reaching the stairwell on the Edge.
	if not taught and sid == "F1" and px >= _x("F1", 7) and p.depth_class == 0:
		taught = true
		_teach_t = 0.0
		creature.reset()
		creature.body = "pool"
		creature.x = _x("F2", 34)
		creature.target = creature.x
		creature.gap_scale = 1.15                   # (2) calm: a little slower
		creature._next_ping = 99.0
		# A rat swims out across the Pool, and the click comes from far out.
		var pool: Dictionary = flood.bodies["pool"]
		rat = flood.add_critter("pool", float(pool.x0) + 20.0, 1.0, 26.0)
		creature._tell()
	if _teach_t >= 0.0:
		var before := _teach_t
		_teach_t += delta
		if before < 1.0 and _teach_t >= 1.0:
			# The first ring: right across the Pool. W, on the ping.
			creature._ticked = false
			creature._holding = false
			creature.add_big_ring(900.0)
			AudioDirector.play_at("ping", Vector2(creature.x, 340.0), -4.0, 0.0, 1400.0, 0.9)
			Narrator.say("dont_move_when_it_calls")
		if _teach_t > 7.5 and creature._next_ping > 50.0:
			creature._next_ping = creature._rhythm()
		if not thing_came and _teach_t > 7.0:
			_thing_from_behind()
		if _teach_t > 10.0:
			_teach_t = -1.0
	# 3) Mid-pool.
	if not mid_reached and sid == "F2" and px >= _x("F2", 24):
		mid_reached = true
		if GameState.torch != null:
			GameState.torch.flicker(1.6)
		creature.gap_scale = 1.0                    # (the calm first stretch is over)
	# 5) The Channel: it comes up behind you.
	if sid == "F4" and p.depth_class >= 2:
		if not channel_started:
			channel_started = true
			_channel_gap = 260.0
			creature.reset()
			creature.body = "channel"
			creature.x = flood.bodies["channel"].x0 + 8.0
			creature._next_ping = 2.5
			creature.gap_scale = 1.0
			# The end: it may quicken here, if you've learned it (LEARNED_RINGS).
			creature.fast_ok = true
		if creature.state == WaterCreature.State.DRIFTING or creature.state == WaterCreature.State.SUSPICIOUS:
			# Closer and closer behind you, but never inside the fair distance.
			_channel_gap = maxf(WaterCreature.STANDOFF + 10.0, _channel_gap - delta * 14.0)
			creature.target = maxf(flood.bodies["channel"].x0 + 8.0, px - _channel_gap)
		if px - creature.x < 130.0 and creature.body == "channel":
			Narrator.say("nearly_there")           # T, struck through, W "don't stop"
	# 6) The Far Side.
	if not far_side_done and sid == "F5" and p.depth_class == 0:
		far_side_done = true
		_far_t = 0.0
		if level.pacing != null:
			level.pacing.hush(5.0, false)
		AudioDirector.hush_drone(5.0)
	if _far_t >= 0.0:
		_far_t += delta
		if _far_t > 1.8 and _far_t - delta <= 1.8:
			creature.body = "channel"
			creature.x = flood.bodies["channel"].x0 + 40.0
			creature.add_ring()
			AudioDirector.play_at("ping", Vector2(creature.x, 330.0), -10.0, 0.0, 1200.0, 0.85)
		if _far_t > 4.0:
			_far_t = -1.0
			_thing_ahead()


## The door behind you on the Edge creaks: the Thing is coming through. It
## won't follow you into the water.
func _thing_from_behind() -> void:
	thing_came = true
	var thing = level.thing
	var door = level.back_door("f1_c1")
	if thing == null or door == null or not thing.stalking or thing.puppet:
		return
	if thing.is_hunting() or thing.watching_water:
		return
	var p = GameState.player
	thing.relocate(door.global_position + Vector2(-60, 0), true, 0.01)
	thing.no_follow = false
	thing.follow_through(door, 0.0)


## Out on the Far Side: it's ahead of you now (it found another way round).
func _thing_ahead() -> void:
	var thing = level.thing
	var p = GameState.player
	if thing != null and thing.stalking and not thing.puppet and p != null and not thing._can_get_to(p.global_position):
		var c3 := Vector2(_x("C3", 15), 320.0)
		thing.relocate(c3, true, 0.5)
	var door = level.back_door("f5_c2")
	if door != null:
		for k in 3:
			await get_tree().create_timer(0.55, false).timeout
			var pl = AudioDirector.play_at("tap", door.global_position + Vector2(80, -20), -14.0, 0.2, 900.0, 0.8)
			if pl != null:
				pl.bus = AudioDirector.MUFFLED_BUS


func _on_ring(moving: bool) -> void:
	if moving:
		_still_streak = 0
		GameState.flood_caught_moving += 1
		return
	GameState.flood_rings_survived += 1
	_still_streak += 1
	if _still_streak >= 3:
		Narrator.say("wait_longer")


func _on_caught(by) -> void:
	if not (by is WaterCreature):
		return
	GameState.flood_deaths += 1
	_still_streak = 0
	if GameState.flood_deaths >= 2 and level.voice != null:
		level.voice._reactive("you_moved")
	# Never a clean reset: something in the water has moved.
	var props := []
	for fp in get_tree().get_nodes_in_group("flood_props"):
		if fp.kind == "float_box" or fp.kind == "hivis" or fp.kind == "crisp_packet":
			props.append(fp)
	if not props.is_empty():
		var fp = props[randi() % props.size()]
		var dx := randf_range(40.0, 90.0) * (1.0 if randf() < 0.5 else -1.0)
		var b: Dictionary = flood.body_at(fp.global_position.x + dx)
		if b.is_empty():
			dx = -dx
		fp.shift(dx)
		last_shifted = "%s %+d px" % [fp.prop_id if fp.prop_id != "" else fp.kind, int(dx)]
	channel_started = false


## F3/F4: what moved after the last death here.
var last_shifted := ""

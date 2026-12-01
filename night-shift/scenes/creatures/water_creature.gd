class_name WaterCreature
extends Node2D
## Something that lives under the flooded section's black water and hunts by
## echolocation. A different creature from the Thing. NEVER SEEN: only its
## rings, bubbles, a bulge and a wake when it moves fast, and now and then
## something brushing past your legs.
##
## PING: every 3-7 s a low wet click (positional, muffled) and a pale ring
## that spreads across the surface at RING_SPEED (rings show even in the dark).
## THE TELL: a tiny tick TICK_LEAD s before each ping.
## THE RULE: if you're moving (faster than MOVE_THRESHOLD) when a ring passes
## you, it knows exactly where you are. Stand still (or barely drift) and the
## ring goes through you. On dry ground or an ankle-deep shelf it can't reach
## you, and its rings don't find you there.
## STATES:
##   DRIFTING    wanders slowly, pings now and then
##   SUSPICIOUS  heard splashing: moves towards it, pings faster
##   HUNTING     a ring caught you moving: a fast wake towards you, rapid wet
##               clicks. Close enough and you're in the water: STRIKE.
##   STRIKE      the rings converge, the surface bulges in front of you, a
##               quick pull under. Caught.
##   LOSING      you stood still through LOSE_RINGS rings while it hunted: it
##               circles where it lost you, then drifts again.
## PRESSURE: the longer you're in the water and the closer it is, the faster
## and closer together the rings.
## BRUSHES: now and then (not hunting) a small ripple by your legs and a soft
## bump. Harmless.
## DRY LAND: it can't reach you. It circles and pings near the edge, then
## drifts off.
## Every state ends: SUSPICIOUS after SUSPICIOUS_TIME of quiet, HUNTING by
## striking or losing you (or you get out, or HUNT_MAX), LOSING after
## LOSE_TIME, the edge circling after EDGE_TIME.

signal pinged(x: float)
signal ring_reached_player(moving: bool)

enum State { DRIFTING, SUSPICIOUS, HUNTING, STRIKE, LOSING }

const RING_SPEED := 120.0
const RING_MAX := 560.0
const TICK_LEAD := 0.3
const MOVE_THRESHOLD := 8.0          # px/s: slower than this is "still"
const PING_GAP := Vector2(3.0, 7.0)
const PING_GAP_SUSPICIOUS := Vector2(2.0, 3.5)
const PING_GAP_HUNTING := Vector2(1.1, 1.7)
const HEAR_RADIUS := 380.0           # it hears splashing / sloshing this far
const DRIFT_SPEED := 14.0
const SUSPICIOUS_SPEED := 34.0
const HUNT_SPEED := 72.0
const STRIKE_RANGE := 14.0
const STRIKE_TIME := 0.9
const LOSE_RINGS := 3
const LOSE_TIME := 4.0
const SUSPICIOUS_TIME := 8.0
const HUNT_MAX := 9.0
const EDGE_TIME := 6.0
const BRUSH_GAP := Vector2(25.0, 60.0)

var level = null
var state := State.DRIFTING
var body := "pool"
var x := 0.0
var target := 0.0
var _home := 0.0
var _home_body := "pool"
var _state_t := 0.0
var _next_ping := 4.0
var _ticked := false
var _still_rings := 0
var _brush_t := 30.0
var _edge := false                    # circling at the edge (you got out)
var _edge_t := 0.0
var _strike_t := 0.0
var _caught := false
var _wet_click_t := 0.0
var _heard_at := 0.0
var _water_t := 0.0                    # how long you've been in the water this crossing
## What the last ring that reached you found (F3): "", "moving", "still".
var last_ring_result := ""
## Hunting on fresh information: its last ring found you moving. After a ring
## goes through you still, it isn't sure: it circles where you were and won't
## strike until a ring finds you moving again.
var _fresh := false
## Beats (FloodDirector): the first crossing is calm (pings further apart),
## from mid-pool on they come faster.
var gap_scale := 1.0
## Stats (GameState / F4).
var rings_survived := 0
var times_caught_moving := 0
var strikes := 0


func _ready() -> void:
	add_to_group("water_creature")
	_home = global_position.x
	x = _home
	target = x
	GameState.noise_made.connect(_on_noise)


func reset() -> void:
	_fresh = false
	lever_pulling = false
	state = State.DRIFTING
	body = _home_body
	x = _home
	target = x
	_state_t = 0.0
	_next_ping = randf_range(PING_GAP.x, PING_GAP.y)
	_ticked = false
	_still_rings = 0
	_edge = false
	_strike_t = 0.0
	_caught = false
	_water_t = 0.0
	last_ring_result = ""
	var fl = GameState.flood
	if fl != null:
		fl.rings.clear()
		fl.surface_marks.clear()


func set_home(px: float, b: String) -> void:
	_home = px
	_home_body = b
	x = px
	body = b
	target = px


func _enter(s: State) -> void:
	state = s
	_state_t = 0.0
	if s == State.HUNTING:
		_still_rings = 0
	if s != State.STRIKE:
		_strike_t = 0.0


func _player_body() -> String:
	var fl = GameState.flood
	var p = GameState.player
	if fl == null or p == null:
		return ""
	var b: Dictionary = fl.body_at(p.global_position.x)
	return str(b.get("id", ""))


## Is the player in the water where it can get them (waist or deeper)?
func _player_reachable() -> bool:
	var p = GameState.player
	return p != null and p.depth_class >= 2 and _player_body() != ""


func _process(delta: float) -> void:
	var fl = GameState.flood
	var p = GameState.player
	if fl == null or p == null or level == null:
		return
	var active: bool = fl.in_flood(p.global_position) or state == State.STRIKE
	_update_rings(delta, fl, p)
	_update_marks(delta, fl)
	if not active:
		return
	_state_t += delta
	if p.depth_class >= 2:
		_water_t += delta
	elif p.depth_class == 0:
		_water_t = maxf(0.0, _water_t - delta * 2.0)
	var px: float = p.global_position.x
	var dist := absf(px - x) if _player_body() == body else 9999.0
	match state:
		State.DRIFTING:
			if absf(target - x) < 4.0 or _state_t > 12.0:
				target = clampf(x + randf_range(-160.0, 160.0), _x_min(), _x_max())
				_state_t = 0.0
			_move(DRIFT_SPEED, delta)
			_brush_t -= delta
			if _brush_t <= 0.0:
				_brush_t = randf_range(BRUSH_GAP.x, BRUSH_GAP.y)
				if _player_reachable():
					_brush(p)
		State.SUSPICIOUS:
			_move(SUSPICIOUS_SPEED, delta)
			if _state_t - _heard_at > SUSPICIOUS_TIME:
				_enter(State.DRIFTING)
		State.HUNTING:
			_move(HUNT_SPEED, delta)
			_wet_click_t -= delta
			if _wet_click_t <= 0.0:
				_wet_click_t = 0.45
				AudioDirector.play_at("ping", Vector2(x, _surface() + 10.0), -16.0, 0.2, 700.0, 1.4)
			_mark_wake()
			if not _player_reachable():
				# You got out (dry ground or a shelf): it can't reach you.
				_edge = true
				_edge_t = 0.0
				_enter(State.LOSING)
			elif _fresh and dist < STRIKE_RANGE + 6.0 and absf(target - px) < 40.0:
				_start_strike()
			elif not _fresh and absf(target - x) < 6.0:
				target = _lost_at + sin(_state_t * 2.0) * 24.0     # not sure: circling
			elif _state_t > HUNT_MAX:
				_enter(State.LOSING)
		State.STRIKE:
			_strike(delta, p)
		State.LOSING:
			# Circling where it lost you (or at the edge where you got out).
			_edge_t += delta
			target = _lost_at + sin(_state_t * 1.6) * 30.0
			_move(SUSPICIOUS_SPEED, delta)
			var limit := EDGE_TIME if _edge else LOSE_TIME
			if _state_t > limit:
				_edge = false
				target = clampf(x + randf_range(-200.0, 200.0), _x_min(), _x_max())
				_enter(State.DRIFTING)
	# Following you between the Pool, the Pump Room and the Channel (it swims
	# the way through you can't see).
	_follow_body(p)
	# Pings.
	if state != State.STRIKE:
		_next_ping -= delta
		if not _ticked and _next_ping <= TICK_LEAD:
			_ticked = true
			AudioDirector.play_at("tick", Vector2(x, _surface()), -22.0, 0.1, 500.0)
		if _next_ping <= 0.0:
			_ping()
	global_position = Vector2(x, _surface() + 18.0)


var _lost_at := 0.0

func _ping() -> void:
	var fl = GameState.flood
	_ticked = false
	var gap: Vector2 = PING_GAP
	if state == State.SUSPICIOUS:
		gap = PING_GAP_SUSPICIOUS
	elif state == State.HUNTING or state == State.LOSING:
		gap = PING_GAP_HUNTING
	# Pressure: longer in the water and closer: faster.
	var pr := pressure()
	_next_ping = randf_range(gap.x, gap.y) * lerpf(1.0, 0.55, pr) * gap_scale
	if fl.is_full(body):
		return
	var pl = AudioDirector.play_at("ping", Vector2(x, _surface() + 12.0), -6.0, 0.08, 900.0, 0.9)
	if pl != null:
		pl.bus = AudioDirector.MUFFLED_BUS          # from under the water
	add_ring()
	pinged.emit(x)


## A ring from here, now.
func add_ring() -> void:
	var fl = GameState.flood
	if fl == null:
		return
	fl.rings.append({"body": body, "x": x, "radius": 0.0, "alpha": 0.9, "owner": self, "reached": false, "props": {}})


## 0..1: how long you've been in the water this crossing, and how close it is.
func pressure() -> float:
	var p = GameState.player
	var near := 0.0
	if p != null and _player_body() == body:
		near = clampf(1.0 - absf(p.global_position.x - x) / 500.0, 0.0, 1.0)
	return clampf(_water_t / 60.0, 0.0, 1.0) * 0.6 + near * 0.4


func _update_rings(delta: float, fl, p) -> void:
	var px: float = p.global_position.x
	var pb := _player_body()
	for i in range(fl.rings.size() - 1, -1, -1):
		var r: Dictionary = fl.rings[i]
		var before := float(r.radius)
		r.radius = before + RING_SPEED * delta
		var rmax := float(r.get("max", RING_MAX))
		r.alpha = clampf(0.9 * (1.0 - float(r.radius) / rmax), 0.0, 0.9)
		if float(r.radius) >= rmax:
			fl.rings.remove_at(i)
			continue
		# Things floating in its path bump as it passes.
		for fp in get_tree().get_nodes_in_group("flood_props"):
			var dxp := absf(fp.global_position.x - float(r.x))
			if not r.props.has(fp.get_instance_id()) and dxp <= float(r.radius) and dxp > before:
				r.props[fp.get_instance_id()] = true
				if fp.has_method("bump") and fl.body_at(fp.global_position.x).get("id", "") == r.body:
					fp.bump()
		# THE RULE: it reaches you. Moving: it knows. Still: it passes through.
		if r.owner == self and not r.reached and r.body == pb:
			var d := absf(px - float(r.x))
			if d <= float(r.radius) and d > before - 1.0:
				r.reached = true
				if p.depth_class >= 2:
					_ring_reached(p)


func _ring_reached(p) -> void:
	# Hauling on the Pump Room lever counts as moving.
	var moving: bool = absf(p.velocity.x) > MOVE_THRESHOLD or (p.interacting and lever_pulling)
	last_ring_result = "moving" if moving else "still"
	_fresh = moving
	ring_reached_player.emit(moving)
	if moving:
		times_caught_moving += 1
		_set_target(p.global_position.x)
		if state != State.HUNTING:
			_enter(State.HUNTING)
			_wet_click_t = 0.0
			AudioDirector.play_at("splash", Vector2(x, _surface()), -10.0, 0.1, 600.0, 0.6)
		else:
			_still_rings = 0
	else:
		rings_survived += 1
		if state == State.HUNTING:
			_still_rings += 1
			if _still_rings >= LOSE_RINGS:
				_lost_at = x
				_enter(State.LOSING)


func _set_target(px: float) -> void:
	target = clampf(px, _x_min(), _x_max())
	_lost_at = target


func _on_noise(origin: Vector2, radius: float) -> void:
	var fl = GameState.flood
	if fl == null or state == State.STRIKE or state == State.HUNTING:
		return
	var p = GameState.player
	if p == null or p.depth_class < 1 or fl.body_at(origin.x).get("id", "") != body:
		return                          # only noise in its water
	if absf(origin.x - x) > minf(HEAR_RADIUS, radius * 1.6):
		return
	_set_target(origin.x)
	_heard_at = _state_t if state == State.SUSPICIOUS else 0.0
	if state != State.SUSPICIOUS:
		_enter(State.SUSPICIOUS)
		_next_ping = minf(_next_ping, randf_range(PING_GAP_SUSPICIOUS.x, PING_GAP_SUSPICIOUS.y))


func _move(speed: float, delta: float) -> void:
	x = move_toward(x, target, speed * delta)


func _x_min() -> float:
	var fl = GameState.flood
	return float(fl.bodies[body].x0) + 6.0 if fl != null and fl.bodies.has(body) else x


func _x_max() -> float:
	var fl = GameState.flood
	return float(fl.bodies[body].x1) - 6.0 if fl != null and fl.bodies.has(body) else x


func _surface() -> float:
	var fl = GameState.flood
	return float(fl.bodies[body].surface) if fl != null and fl.bodies.has(body) else global_position.y


## The way between the bodies: the Pool <-> the Pump Room (under the door you
## take), the Pool <-> the Channel (they meet).
func _follow_body(p) -> void:
	var pb := _player_body()
	if pb == "" or pb == body or state == State.STRIKE:
		return
	if state != State.HUNTING and state != State.SUSPICIOUS:
		return
	var fl = GameState.flood
	if fl.is_full(pb):
		return
	var link := _link(body, pb)
	if link.is_empty():
		return
	target = float(link.from_x)
	if absf(x - float(link.from_x)) < 6.0:
		body = pb
		x = float(link.to_x)
		_set_target(p.global_position.x)


func _link(a: String, b: String) -> Dictionary:
	var fl = GameState.flood
	if level == null:
		return {}
	var door_pool = level.back_door("f2_f3")
	var door_pump = level.back_door("f3_f2")
	if a == "pool" and b == "pump" and door_pool != null and door_pump != null:
		return {"from_x": door_pool.global_position.x, "to_x": door_pump.global_position.x}
	if a == "pump" and b == "pool" and door_pool != null and door_pump != null:
		return {"from_x": door_pump.global_position.x, "to_x": door_pool.global_position.x}
	if a == "pool" and b == "channel" and fl.bodies.has("channel"):
		var cx := float(fl.bodies["channel"].x0)
		return {"from_x": cx - 4.0, "to_x": cx + 6.0}
	if a == "channel" and b == "pool" and fl.bodies.has("channel"):
		var cx2 := float(fl.bodies["channel"].x0)
		return {"from_x": cx2 + 4.0, "to_x": cx2 - 6.0}
	return {}


# ---------------------------------------------------------------- the strike

func _start_strike() -> void:
	_enter(State.STRIKE)
	strikes += 1
	var fl = GameState.flood
	var p = GameState.player
	# The rings converge on you.
	for k in 3:
		fl.rings.append({"body": body, "x": p.global_position.x, "radius": 60.0 + k * 30.0, "alpha": 0.8,
				"owner": null, "reached": true, "props": {}, "converge": true})


func _strike(delta: float, p) -> void:
	var fl = GameState.flood
	_strike_t += delta
	var px: float = p.global_position.x
	# Converging rings shrink onto you; the surface bulges in front of you.
	for r in fl.rings:
		if r.get("converge", false):
			r.radius = maxf(0.0, float(r.radius) - 140.0 * delta)
	if not _caught and not p.input_locked and p.depth_class < 2:
		# You got up onto a shelf before it had you: it can't reach you there.
		for r in fl.rings:
			if r.get("converge", false): r.alpha = 0.0
		_edge = true
		_lost_at = x
		_enter(State.LOSING)
		return
	var front := px + float(p.facing) * 10.0
	fl.surface_marks.append({"body": body, "x": front, "size": 10.0 + _strike_t * 10.0, "height": 2.0 + _strike_t * 6.0, "alpha": 0.9, "life": 0.08})
	if _strike_t > STRIKE_TIME * 0.6 and not p.input_locked:
		p.input_locked = true
	if _strike_t >= STRIKE_TIME and not _caught:
		_caught = true
		# Pulled under: the view dips below the waterline into the black.
		AudioDirector.play_at("pull_under", p.global_position, 2.0, 0.05, 600.0)
		var tw := create_tween()
		tw.tween_property(p.camera, "position:y", p.camera.position.y + 60.0, 0.25)
		await tw.finished
		p.input_locked = false
		notice_why = "pulled you under"
		GameState.player_caught.emit(self)


## The Pump Room lever: pulling it is loud. It hunts you, fast, wherever it is.
var lever_pulling := false

func on_lever(pulling: bool) -> void:
	lever_pulling = pulling
	if not pulling or state == State.STRIKE:
		return
	var p = GameState.player
	if p == null:
		return
	# It heard the lever: it comes, hunting, pinging fast. It only knows
	# exactly where you are once a ring catches you hauling on it.
	_set_target(p.global_position.x)
	if state != State.HUNTING:
		_fresh = false
		_enter(State.HUNTING)
		_wet_click_t = 0.0
		_next_ping = minf(_next_ping, randf_range(PING_GAP_HUNTING.x, PING_GAP_HUNTING.y))


## A ring that carries further than usual (the teaching ping: right across the Pool).
func add_big_ring(max_r: float) -> void:
	add_ring()
	GameState.flood.rings[-1]["max"] = max_r


## For the death log and F3 (the Thing has one too).
var notice_why := ""


# --------------------------------------------------------- wakes, bulges, brushes

func _mark_wake() -> void:
	var fl = GameState.flood
	if fl == null or randf() > 0.35:
		return
	fl.surface_marks.append({"body": body, "x": x, "size": 8.0, "height": 2.0, "alpha": 0.6, "life": 0.4})


func _update_marks(delta: float, fl) -> void:
	for i in range(fl.surface_marks.size() - 1, -1, -1):
		var m: Dictionary = fl.surface_marks[i]
		m.life = float(m.life) - delta
		m.alpha = float(m.alpha) * 0.94
		if float(m.life) <= 0.0:
			fl.surface_marks.remove_at(i)


## Something brushes past your legs: a small ripple, a soft bump. Harmless.
func _brush(p) -> void:
	var fl = GameState.flood
	x = p.global_position.x - float(p.facing) * 12.0
	target = x - float(p.facing) * 120.0
	AudioDirector.play_at("brush", p.global_position, -8.0, 0.1, 200.0)
	fl.surface_marks.append({"body": body, "x": p.global_position.x + 6.0, "size": 5.0, "height": 1.0, "alpha": 0.7, "life": 0.6})
	p.shake(0.6, 0.15)
	brushes += 1


var brushes := 0


func debug_text() -> String:
	var names := ["DRIFTING", "SUSPICIOUS", "HUNTING", "STRIKE", "LOSING"]
	return "%s%s in %s at x %d, next ping %.1f s, pressure %.2f" % [names[state], " (at the edge)" if _edge else "",
			body, int(x), maxf(0.0, _next_ping), pressure()]

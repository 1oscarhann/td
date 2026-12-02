class_name WaterCreature
extends Node2D
## Something that lives under the flooded section's black water and hunts by
## echolocation. A different creature from the Thing. NEVER SEEN: only its
## rings, bubbles, a bulge and a wake when it moves fast, and now and then
## something brushing past your legs.
##
## THE FAIRNESS RULES (water fairness pass):
##  - THE TELL: every ping starts with a wet click from where it is (and a few
##    bubbles), TELL_LEAD = 1 s before the ring.
##  - THE RING is always visible on the surface (not beam-only), bright enough
##    to read on black water until it fades over its very end.
##  - WARNING: it never starts a ping closer than MIN_PING_DIST to you, and it
##    holds still from the click to the ring: the ring alone gives you >= 0.6 s.
##  - MOVING means real walking (faster than MOVE_THRESHOLD, 20 px/s; wading
##    is 38-41). Drift and the torch never count. Hauling on the Pump Room
##    lever does (it's your whole body, and it's loud).
##  - RHYTHM: steady (GAP_* +-0.25 s), never two rings within RING_MIN_GAP.
##    It only quickens (GAP_LEARNED) once you've stood through LEARNED_RINGS
##    rings and the Director says it may (the Channel).
##  - FIRST DETECTION IS NOT DEATH: it SURFACES SURFACE_DIST from you (a big
##    splash, a low sound, its back breaking the water, turning your way) and
##    comes for you, slowly. Detected again within ALERT_TIME, or still in the
##    water when it reaches you: it grabs you.
##  - OUT OF THE WATER (shelves, pipes, ledges: ankle deep or dry) its rings
##    don't find you.
## STATES:
##   DRIFTING    wanders, never closer than STANDOFF to you; pings on the rhythm
##   SUSPICIOUS  heard splashing: comes to STANDOFF from it, pings a bit faster
##   HUNTING     (alerted) it surfaced: closing in at ALERT_APPROACH px/s
##   STRIKE      the rings converge, the surface bulges in front of you, a
##               quick pull under. Caught.
##   LOSING      you got out: it circles at the edge, then drifts again.
## BRUSHES: now and then something brushes your legs. Harmless.
## Every state ends: SUSPICIOUS after SUSPICIOUS_TIME of quiet, HUNTING by
## striking or you getting out, LOSING after EDGE_TIME.

signal pinged(x: float)
signal ring_reached_player(moving: bool)

enum State { DRIFTING, SUSPICIOUS, HUNTING, STRIKE, LOSING }

const RING_SPEED := 120.0
const RING_MAX := 560.0
## The tell: a wet click from where it is, this long before the ring.
const TELL_LEAD := 1.0
## (The bot: how often a player notices the click. The old 0.3 s tick: 0.6.)
const TELL_HEARD := 0.9
## Real walking only (wading is 38-41 px/s). Slower than this is "still".
const MOVE_THRESHOLD := 20.0
const RING_MIN_GAP := 1.5
## It won't click (start a ping) closer to you than this: the ring then takes
## >= 0.66 s to reach you even if you walk at it for the whole second.
const MIN_PING_DIST := 120.0
## The rhythm (s between pings), +-RHYTHM_JITTER.
const GAP_DRIFT := 3.4
const GAP_SUSPICIOUS := 2.8
const GAP_ALERT := 3.0
const GAP_LEARNED := 2.2
const RHYTHM_JITTER := 0.25
const LEARNED_RINGS := 6
## How close it comes to you (or a noise) when it isn't hunting you.
const STANDOFF := 140.0
## First detection: where it surfaces, how long you have, how fast it closes.
const SURFACE_DIST := 150.0
const ALERT_TIME := 10.0
const ALERT_APPROACH := 10.0
const GRAB_RANGE := 18.0
const HEAR_RADIUS := 380.0           # it hears splashing / sloshing this far
const DRIFT_SPEED := 14.0
## Prowling: when you're in its water it keeps moving round you (ahead of you
## as often as behind), PROWL_SPEED when its spot is far off.
const PROWL_SPEED := 36.0
const PROWL_RANGE := Vector2(140.0, 320.0)
const PROWL_EVERY := Vector2(5.0, 8.0)
## Through the ways between the Pool, the Pump Room and the Channel (unseen).
const FOLLOW_SPEED := 70.0
const SUSPICIOUS_SPEED := 44.0       # (a bit faster than you wade: it keeps up)
const STRIKE_TIME := 0.9
const SUSPICIOUS_TIME := 8.0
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
## From the click to the ring it holds still (the ring comes from the click).
var _holding := false
var _clock := 0.0
var _last_ring_t := -100.0
## When a ring last found you moving (first detection); -100 = not lately.
var _detected_t := -100.0
## The Director allows the quicker rhythm here (the Channel), once learned.
var fast_ok := false
var detections := 0
var surfacings := 0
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
## Beats (FloodDirector): the first crossing is calm (pings a little further
## apart). Never quicker than the rhythm here: that's fast_ok's job.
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
	lever_pulling = false
	state = State.DRIFTING
	body = _home_body
	x = _home
	# (After a death: never back right next to where you come back.)
	var p = GameState.player
	var fl0 = GameState.flood
	if p != null and fl0 != null and fl0.bodies.has(body) and _player_body() == body and absf(p.global_position.x - x) < 250.0:
		var b0: Dictionary = fl0.bodies[body]
		var px0: float = p.global_position.x
		x = float(b0.x0) + 12.0 if absf(px0 - float(b0.x0)) > absf(px0 - float(b0.x1)) else float(b0.x1) - 12.0
	target = x
	_state_t = 0.0
	_next_ping = _rhythm() + 1.0
	_ticked = false
	_holding = false
	_detected_t = -100.0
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
	_clock += delta
	var active: bool = fl.in_flood(p.global_position) or state == State.STRIKE
	_update_rings(delta, fl, p)
	_update_marks(delta, fl)
	_update_critters(delta, fl)
	if not active:
		return
	_state_t += delta
	if p.depth_class >= 2:
		_water_t += delta
	elif p.depth_class == 0:
		_water_t = maxf(0.0, _water_t - delta * 2.0)
	var px: float = p.global_position.x
	var same := _player_body() == body
	var dist := absf(px - x) if same else 9999.0
	match state:
		State.DRIFTING:
			if same and p.depth_class >= 1:
				# Prowling round you: a new spot every few seconds, ahead of
				# you as often as behind, never inside STANDOFF.
				if _state_t > _prowl_next or absf(target - x) < 4.0:
					_state_t = 0.0
					_prowl_next = randf_range(PROWL_EVERY.x, PROWL_EVERY.y)
					var side := 1.0 if randf() < 0.5 else -1.0
					target = clampf(px + side * randf_range(PROWL_RANGE.x, PROWL_RANGE.y), _x_min(), _x_max())
				_move(PROWL_SPEED if absf(target - x) > 120.0 else DRIFT_SPEED, delta)
			else:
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
			# It heard you: it follows the splashing, STANDOFF off, and now and
			# then swims past you to the other side (its wake goes by you).
			if same:
				_sus_flip -= delta
				if _sus_flip <= 0.0:
					_sus_flip = randf_range(5.0, 8.0)
					_sus_side = -_sus_side
				target = clampf(px + _sus_side * STANDOFF, _x_min(), _x_max())
			_move(SUSPICIOUS_SPEED, delta)
			if _state_t - _heard_at > SUSPICIOUS_TIME:
				_enter(State.DRIFTING)
		State.HUNTING:
			# Alerted: it surfaced, it knows roughly where you are, and it's
			# coming. Slowly. Get out.
			target = px
			if not _holding:
				x = move_toward(x, px, ALERT_APPROACH * delta)
			_wet_click_t -= delta
			if _wet_click_t <= 0.0:
				_wet_click_t = 0.9
				_mark_wake()
			if not _player_reachable():
				# You got out (dry ground, a shelf, a pipe): it can't reach you.
				_edge = true
				_edge_t = 0.0
				_lost_at = x
				_enter(State.LOSING)
			elif dist <= GRAB_RANGE:
				notice_why = "you were still in the water when it reached you"
				_start_strike()
		State.STRIKE:
			_strike(delta, p)
		State.LOSING:
			# Circling where you got out (or where it lost you).
			_edge_t += delta
			target = _lost_at + sin(_state_t * 1.6) * 30.0
			_move(SUSPICIOUS_SPEED, delta)
			if _state_t > EDGE_TIME:
				_edge = false
				target = clampf(x + randf_range(-200.0, 200.0), _x_min(), _x_max())
				_enter(State.DRIFTING)
	# Not hunting you: it keeps its distance (it never pings from under you).
	# (Suspicious, it may swim past you; it still never clicks inside
	# MIN_PING_DIST.)
	if same and state == State.DRIFTING and _player_reachable():
		if absf(target - px) < STANDOFF:
			var side := signf(x - px) if absf(x - px) > 1.0 else 1.0
			var away := px + side * STANDOFF
			if away < _x_min() or away > _x_max():
				away = px - side * STANDOFF
			target = clampf(away, _x_min(), _x_max())
	# Following you between the Pool, the Pump Room and the Channel (it swims
	# the way through you can't see).
	_follow_body(p)
	# Pings: the click, then (holding still) the ring a second later.
	if state != State.STRIKE:
		_next_ping -= delta
		if not _ticked and _next_ping <= TELL_LEAD:
			# (Anywhere in its water, a shelf too: you could step off into it.)
			if same and dist < MIN_PING_DIST:
				# Too close to give you fair warning: not yet.
				_next_ping = TELL_LEAD + 0.4
				if state != State.HUNTING:
					# It eases off. (Alerted, that close, it's just coming for you.)
					var side2 := signf(x - px) if absf(x - px) > 1.0 else 1.0
					target = clampf(px + side2 * STANDOFF, _x_min(), _x_max())
			else:
				_tell()
		if _next_ping <= 0.0:
			_ping()
	global_position = Vector2(x, _surface() + 18.0)


## The tell: a wet click from where it is, and bubbles. The ring comes 1 s later.
func _tell() -> void:
	_ticked = true
	_holding = true
	if GameState.flood == null or GameState.flood.is_full(body):
		return
	var pl = AudioDirector.play_at("wet_click", Vector2(x, _surface()), -4.0, 0.06, 900.0)
	if pl != null:
		pl.bus = AudioDirector.CREATURE_WORLD_BUS
	for k in 4:
		GameState.flood.surface_marks.append({"body": body, "x": x + randf_range(-5.0, 5.0), "size": 2.0, "height": 1.0,
				"alpha": 0.9, "life": 0.5 + k * 0.15, "bubble": true})


## The steady rhythm for the state it's in.
func _rhythm() -> float:
	var gap := GAP_DRIFT * maxf(1.0, gap_scale)
	if state == State.SUSPICIOUS:
		gap = GAP_SUSPICIOUS
	elif state == State.HUNTING or state == State.LOSING:
		gap = GAP_ALERT
	if fast_ok and rings_survived >= LEARNED_RINGS:
		gap = minf(gap, GAP_LEARNED)
	return maxf(RING_MIN_GAP, gap + randf_range(-RHYTHM_JITTER, RHYTHM_JITTER))


var _lost_at := 0.0
var _prowl_next := 0.0
var _sus_side := 1.0
var _sus_flip := 6.0

func _ping() -> void:
	var fl = GameState.flood
	_ticked = false
	_holding = false
	# Never two rings within RING_MIN_GAP (a Director ring may have just gone).
	if _clock - _last_ring_t < RING_MIN_GAP:
		_next_ping = RING_MIN_GAP - (_clock - _last_ring_t)
		_ticked = true
		_holding = true
		return
	_next_ping = _rhythm()
	if fl.is_full(body):
		return
	var pl = AudioDirector.play_at("ping", Vector2(x, _surface() + 12.0), -6.0, 0.08, 900.0, 0.9)
	if pl != null:
		pl.bus = AudioDirector.MUFFLED_BUS          # from under the water
	add_ring()
	pinged.emit(x)


## A ring from here, now.
func add_ring() -> bool:
	var fl = GameState.flood
	if fl == null:
		return false
	if _clock - _last_ring_t < RING_MIN_GAP:
		return false                                  # (never two within 1.5 s)
	_last_ring_t = _clock
	fl.rings.append({"body": body, "x": x, "radius": 0.0, "alpha": 0.95, "owner": self, "reached": false, "props": {}})
	return true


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
		# Readable all the way: bright, and it only fades over its last 15%.
		var kr := float(r.radius) / rmax
		r.alpha = clampf(lerpf(0.95, 0.7, kr) * clampf((1.0 - kr) / 0.15, 0.0, 1.0), 0.0, 0.95)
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
		# The rat (anything swimming): moving when the ring reaches it.
		if r.owner == self:
			for c in fl.critters:
				var ck := "c%d" % int(c.id)
				if c.body == r.body and not c.taken and not r.props.has(ck):
					var dc := absf(float(c.x) - float(r.x))
					if dc <= float(r.radius) and dc > before - 1.0:
						r.props[ck] = true
						if float(c.speed) > MOVE_THRESHOLD:
							_take_critter(c)
		# THE RULE: it reaches you. Moving: it knows. Still: it passes through.
		if r.owner == self and not r.reached and r.body == pb:
			var d := absf(px - float(r.x))
			if d <= float(r.radius) and d > before - 1.0:
				r.reached = true
				if p.depth_class >= 2:
					_ring_reached(p)


func _ring_reached(p) -> void:
	# Real walking only (the torch never counts). Hauling on the Pump Room
	# lever counts: it's your whole body, and it's loud.
	var moving: bool = absf(p.velocity.x) > MOVE_THRESHOLD or (p.interacting and lever_pulling)
	last_ring_result = "moving" if moving else "still"
	ring_reached_player.emit(moving)
	if moving:
		times_caught_moving += 1
		detections += 1
		if _clock - _detected_t < ALERT_TIME:
			# The second time within 10 s: it has you.
			notice_why = "a ring found you moving twice in %.0f s" % (_clock - _detected_t)
			_start_strike()
			return
		_detected_t = _clock
		_surface_near(p)
	else:
		rings_survived += 1


## The nearest place out of the water from where you are (a shelf, a ledge,
## dry ground past the water's end).
func nearest_safe_x(p) -> float:
	var fl = GameState.flood
	var px: float = p.global_position.x
	var row := int((p.global_position.y - 8.0) / 16.0)
	var best := px
	var best_d := INF
	var k := -640.0
	while k <= 640.0:
		var sx := px + k
		var fy := stand_y(sx, row)
		if fy < INF and fl.depth_class(Vector2(sx, fy - 1.0)) <= 1 and absf(k) < best_d:
			best_d = absf(k)
			best = sx
		k += 8.0
	return best


## Where you'd stand at x, starting from feet row `row`: the floor there, or
## the top of a step up to 3 tiles above you. INF if it's a wall.
func stand_y(sx: float, row: int) -> float:
	if level == null:
		return INF
	var cx := int(floor(sx / 16.0))
	for up in 4:
		var r := row - up
		if level._is_open(cx, r):
			return level._floor_y(Vector2i(cx, r))
	return INF


## First detection: it comes up out of the black near you. A big splash, a
## low sound, its back breaking the surface, turning your way. Then it comes.
func _surface_near(p) -> void:
	var fl = GameState.flood
	var px: float = p.global_position.x
	# Never between you and your way out: it comes up on the far side from
	# the nearest shelf / ledge / dry ground.
	var safe := nearest_safe_x(p)
	var side := signf(px - safe) if absf(px - safe) > 1.0 else (signf(x - px) if absf(x - px) > 1.0 else 1.0)
	var at := px + side * SURFACE_DIST
	if at < _x_min() or at > _x_max():
		at = clampf(at, _x_min(), _x_max())
	x = at
	target = px
	_enter(State.HUNTING)
	surfacings += 1
	_wet_click_t = 0.6
	# It surfaces between rings: the next one comes on the alert rhythm.
	_next_ping = maxf(_next_ping, GAP_ALERT)
	_ticked = false
	_holding = false
	AudioDirector.play_at("splash", Vector2(x, _surface()), 4.0, 0.05, 900.0, 0.55)
	AudioDirector.play_at("growl", Vector2(x, _surface() + 6.0), -2.0, 0.05, 900.0, 0.6)
	fl.surface_marks.append({"body": body, "x": x, "size": 22.0, "height": 9.0, "alpha": 1.0, "life": 1.8,
			"hump": true, "face": signf(px - x), "age": 0.0})
	for k in 10:
		fl.surface_marks.append({"body": body, "x": x + randf_range(-26.0, 26.0), "size": 3.0, "height": randf_range(4.0, 10.0),
				"alpha": 0.9, "life": 0.4 + randf() * 0.4, "bubble": true})
	p.shake(1.2, 0.25)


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
	# It comes towards the noise, to STANDOFF from it (never under you).
	var side := signf(x - origin.x) if absf(x - origin.x) > 1.0 else 1.0
	_set_target(origin.x + side * STANDOFF)
	_heard_at = _state_t if state == State.SUSPICIOUS else 0.0
	if state != State.SUSPICIOUS:
		_enter(State.SUSPICIOUS)
		_sus_side = side
		_sus_flip = randf_range(5.0, 8.0)


func _move(speed: float, delta: float) -> void:
	if _holding:
		return                       # from the click to the ring it stays put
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
	if not _holding:
		x = move_toward(x, target, FOLLOW_SPEED * get_process_delta_time())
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
	if notice_why == "":
		notice_why = "reached you in the water"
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
	if _strike_t > STRIKE_TIME * 0.6 and not p.input_locked and not _caught:
		p.input_locked = true
	if _strike_t >= STRIKE_TIME and not _caught:
		_caught = true
		# Pulled under: the view dips below the waterline into the black.
		AudioDirector.play_at("pull_under", p.global_position, 2.0, 0.05, 600.0)
		var tw := create_tween()
		tw.tween_property(p.camera, "position:y", p.camera.position.y + 60.0, 0.25)
		await tw.finished
		p.input_locked = false
		GameState.player_caught.emit(self)
		notice_why = ""


## The Pump Room lever: pulling it is loud. It comes (to STANDOFF).
var lever_pulling := false

func on_lever(pulling: bool) -> void:
	lever_pulling = pulling
	if not pulling or state == State.STRIKE:
		return
	var p = GameState.player
	if p == null:
		return
	# It heard the lever: it comes (to STANDOFF) and pings on the suspicious
	# rhythm. A ring that finds you hauling counts as moving.
	if state == State.HUNTING:
		return
	var px: float = p.global_position.x
	var side := signf(x - px) if absf(x - px) > 1.0 else 1.0
	_set_target(px + side * STANDOFF)
	_heard_at = _state_t if state == State.SUSPICIOUS else 0.0
	if state != State.SUSPICIOUS:
		_enter(State.SUSPICIOUS)


## A ring that carries further than usual (the teaching ping: right across the Pool).
func add_big_ring(max_r: float) -> void:
	if add_ring():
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
	var alert := _clock - _detected_t
	return "%s%s in %s at x %d, %s %.1f s (rhythm %s), %s, rings stood through %d" % [names[state], " (at the edge)" if _edge else "",
			body, int(x), "ring in" if _ticked else "next click in", maxf(0.0, _next_ping - (0.0 if _ticked else TELL_LEAD)),
			"quick (learned)" if fast_ok and rings_survived >= LEARNED_RINGS else "steady",
			("FOUND YOU %.0f s ago: again within %.0f s = grabbed" % [alert, ALERT_TIME - alert]) if alert < ALERT_TIME else "hasn't found you",
			rings_survived]


# --------------------------------------------------------------- the rat (teaching)

## A ring found something swimming: a fast wake to it, then it's pulled under.
func _take_critter(c: Dictionary) -> void:
	c.taken = true
	var fl = GameState.flood
	var from := x
	var to := float(c.x)
	for k in 12:
		fl.surface_marks.append({"body": c.body, "x": lerpf(from, to, k / 12.0), "size": 9.0, "height": 2.5,
				"alpha": 0.8, "life": 0.15 + k * 0.05})
	await get_tree().create_timer(0.7, false).timeout
	if not is_instance_valid(self):
		return
	x = to
	target = to + 200.0
	c.under = true
	AudioDirector.play_at("splash", Vector2(to, _surface()), 0.0, 0.05, 900.0, 0.8)
	AudioDirector.play_at("pull_under", Vector2(to, _surface()), -2.0, 0.05, 900.0, 1.2)
	for k in 8:
		fl.surface_marks.append({"body": c.body, "x": to + randf_range(-10.0, 10.0), "size": 2.0, "height": randf_range(2.0, 7.0),
				"alpha": 0.9, "life": 0.5 + randf() * 0.8, "bubble": true})
	critters_taken += 1


var critters_taken := 0


func _update_critters(delta: float, fl) -> void:
	for i in range(fl.critters.size() - 1, -1, -1):
		var c: Dictionary = fl.critters[i]
		if c.under:
			c.life = float(c.life) - delta
			if float(c.life) <= 0.0:
				fl.critters.remove_at(i)
			continue
		if not c.taken:
			c.x = float(c.x) + float(c.speed) * float(c.dir) * delta
			var b: Dictionary = fl.bodies.get(c.body, {})
			if b.is_empty() or float(c.x) < float(b.x0) + 4.0 or float(c.x) > float(b.x1) - 4.0:
				fl.critters.remove_at(i)

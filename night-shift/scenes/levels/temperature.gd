extends Node2D
## Temperature: atmosphere only. No UI, never explained.
##   top (the shop + zone 1): cold. Breath fog every ~3 s (bigger and quicker
##     after running, never while you hold your breath or hide), frost on the
##     first pipes, a slightly cool tint (the zones' darkness colours).
##   zone 2: neutral. Condensation drips off the pipes; the breath fog fades
##     out across the zone.
##   zone 3 / the water: steam off the warm water (the water's own steam), and
##     W says "why's the water warm" the first time you step in.
##   zone 4: heat shimmer along the floors and ceilings, sweat running down the
##     walls, warm light, a slight low-pass on the ambience.
##   Pipe gauges along the way read 4, 11, 19, 28, 37, in order. Nothing
##     comments on the 37.
##   From zone 3 on, T uses warmth as bait: "come get warm" (standing at the
##     water's edge), "it's nicer down here" (turning back). The title drop
##     stays T's zone 4 line; nothing says it before then.
## F3 shows a TEMPERATURE line (debug_line).

const GAUGES := [4, 11, 19, 28, 37]
const GAUGE_SCRIPT := preload("res://scenes/props/gauge.gd")
const SHIMMER_SHADER := preload("res://scenes/levels/heat_shimmer.gdshader")
## Breath: seconds between puffs (calm / after running).
const PUFF_GAP := 3.0
const PUFF_GAP_RAN := 1.6
## How long "after running" lasts.
const RAN_FOR := 4.0
const EDGE_WAIT := 3.0           # standing at the water's edge -> "come get warm"
const RETREAT_TIME := 6.0        # walking back towards the shop -> "it's nicer down here"

var level = null
var gauges: Array = []
var _zone2_x := Vector2(0, 1)    # zone 2's left and right edge (px): the fog fades across it
var _puffs: Array = []            # {p, v, age, size}
var _next_puff := 1.0
var _ran_t := 99.0
var _drips: Array = []            # condensation: {pipe, x, y, grow, fall, vy}
var _sweat: Array = []            # zone 4: {p, speed, len}
var _frost_pipes: Array = []
var _drip_pipes: Array = []
var _heat_layer: CanvasLayer
var _edge_t := 0.0
var _retreat_t := 0.0
var _t := 0.0
var stepped_in := false
## Its own dice: atmosphere never shifts the gameplay's random numbers.
var _rng := RandomNumberGenerator.new()
var last_puff_size := 0.0
var puffs_made := 0


const PIPE_SCENE := preload("res://scenes/props/pipe.tscn")
## Pipe runs under the ceilings at the top (the level had none in zone 1 and
## few in zone 2): section id -> [from, to] as fractions of its width.
const COLD_PIPES := {"B1": [0.15, 0.85], "B2": [0.1, 0.7], "B3": [0.3, 0.95],
		"Z2-1": [0.1, 0.6], "Z2-2": [0.4, 0.9], "Z2-3": [0.1, 0.5]}


func _ready() -> void:
	z_as_relative = false
	z_index = 6
	# (The level builds its tiles and props after this node exists.)
	_setup.call_deferred()


## Breath fog draws on its own layer over the zone's darkness (like the
## water's rings): the darkness would swallow it, but cold breath catches
## whatever light there is.
var _breath_layer: CanvasLayer
var _breath_node: Node2D


func _setup() -> void:
	_breath_layer = CanvasLayer.new()
	_breath_layer.layer = 4
	_breath_layer.follow_viewport_enabled = true
	add_child(_breath_layer)
	_breath_node = Node2D.new()
	_breath_node.draw.connect(_draw_breath)
	_breath_layer.add_child(_breath_node)
	_measure_zone2()
	_add_cold_pipes()
	_dress_pipes()
	_place_gauges()
	_build_heat()


func _add_cold_pipes() -> void:
	for s: Dictionary in level.SECTIONS:
		if not COLD_PIPES.has(s.id):
			continue
		var r: Array = COLD_PIPES[s.id]
		var x0 := int(lerpf(float(s.x0), float(s.x1), r[0]))
		var x1 := int(lerpf(float(s.x0), float(s.x1), r[1]))
		var pipe: Sprite2D = PIPE_SCENE.instantiate()
		pipe.position = Vector2(x0 * 16, float(s.top) * 16.0 + 6.0)
		pipe.region_rect = Rect2(0, 0, (x1 - x0) * 16, 6)
		level.get_node("Props").add_child(pipe)


# ------------------------------------------------------------------ set up

func _measure_zone2() -> void:
	var lo := INF
	var hi := -INF
	for s: Dictionary in level.SECTIONS:
		if int(s.zone) == 2 and not s.has("off"):     # (a side room built far off: see cold_at)
			lo = minf(lo, float(s.x0) * 16.0)
			hi = maxf(hi, float(s.x1) * 16.0)
	if lo < hi:
		_zone2_x = Vector2(lo, hi)


func _zone_of(p: Vector2) -> int:
	var sec: Dictionary = level.section_at(p)
	if sec.is_empty():
		return 0 if p.y < 160.0 else -1          # (the shop is up top, outside the sections)
	return int(sec.zone)


## The pipes: frost on the first ones (the top), condensation in zone 2.
func _dress_pipes() -> void:
	var pipes := []
	for n in level.get_node("Props").get_children():
		if n is Sprite2D and n.scene_file_path.ends_with("pipe.tscn"):
			pipes.append(n)
	pipes.sort_custom(func(a, b): return a.position.x < b.position.x)
	for p in pipes:
		var z := _zone_of(p.position + Vector2(8, 12))
		if z <= 1 and z >= 0:
			_frost_pipes.append(p)
			var fr := Node2D.new()
			fr.position = p.position
			fr.draw.connect(_draw_frost.bind(fr, p))
			level.get_node("Props").add_child(fr)
		elif z == 2:
			_drip_pipes.append(p)


func _pipe_len(p: Sprite2D) -> float:
	return p.region_rect.size.x


## Frost: a pale crust along the top, rime speckles, a few short icicles.
func _draw_frost(fr: Node2D, p: Sprite2D) -> void:
	var w := _pipe_len(p)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p.position.x) * 31 + int(p.position.y)
	var rime := Color(0.80, 0.88, 0.95, 0.85)
	var faint := Color(0.70, 0.80, 0.90, 0.45)
	var x := 0.0
	while x < w:
		var run := rng.randf_range(3.0, 10.0)
		if rng.randf() < 0.7:
			fr.draw_rect(Rect2(x, -1, minf(run, w - x), 1), rime)
		x += run + rng.randf_range(0.0, 4.0)
	for i in int(w / 6.0):
		fr.draw_rect(Rect2(rng.randf_range(0.0, w), rng.randf_range(0.0, 5.0), 1, 1), faint)
	for i in int(w / 24.0):
		var ix := rng.randf_range(2.0, w - 2.0)
		fr.draw_rect(Rect2(ix, 6, 1, rng.randi_range(1, 3)), rime)


## The gauges, in the order you reach them: one per stretch of the way down.
func _place_gauges() -> void:
	# Where: zone 1's first pipe, zone 2's, zone 3's first and its last
	# stretch, zone 4. A pipe if there is one, else the gauge brings its own.
	var plan := [[1, "first"], [2, "first"], [3, "first"], [3, "last"], [4, "last"]]   # (the 37: half sunk in the Warm Room's wall)
	var by_zone := {}
	for s: Dictionary in level.SECTIONS:
		var z := int(s.zone)
		if not by_zone.has(z):
			by_zone[z] = []
		by_zone[z].append(s)
	for z in by_zone:
		(by_zone[z] as Array).sort_custom(func(a, b): return int(a.x0) < int(b.x0))
	for i in plan.size():
		var z: int = plan[i][0]
		var secs: Array = by_zone.get(z, [])
		if secs.is_empty():
			continue
		var s: Dictionary = secs[0] if plan[i][1] == "first" else secs[secs.size() - 1]
		var g: Node2D = GAUGE_SCRIPT.new()
		g.reading = GAUGES[i]
		# Under the ceiling, a third of the way into the section.
		var cx := int(lerpf(float(s.x0), float(s.x1), 0.35))
		var top := float(s.top) * 16.0
		g.position = Vector2(cx * 16.0 + 8.0, top + 22.0)
		g.ceiling_y = top
		g.name = "Gauge%d" % GAUGES[i]
		if z == 4:
			g.sunk = true
			g.position = Vector2(lerpf(float(s.x0), float(s.x1), 0.45) * 16.0, float(s.floor) * 16.0 - 30.0)
		level.get_node("Props").add_child(g)
		gauges.append(g)


## Zone 4's heat shimmer: strips along the floors and under the ceilings, on
## their own layer over the world (they bend what's already drawn).
func _build_heat() -> void:
	_heat_layer = CanvasLayer.new()
	_heat_layer.layer = 3
	_heat_layer.follow_viewport_enabled = true
	_heat_layer.visible = false
	add_child(_heat_layer)
	for s: Dictionary in level.SECTIONS:
		if int(s.zone) != 4:
			continue
		var x0 := float(s.x0) * 16.0
		var w := (float(s.x1) - float(s.x0)) * 16.0
		var floor_y := (float(s.floor) + 1.0) * 16.0
		var top := float(s.top) * 16.0
		_strip(Rect2(x0, floor_y - 26.0, w, 26.0), false)
		_strip(Rect2(x0, top, w, 18.0), true)
		_strip(Rect2(x0, top, 14.0, floor_y - top), false, true)
		_strip(Rect2(x0 + w - 14.0, top, 14.0, floor_y - top), false, true)


func _strip(r: Rect2, from_top: bool, side := false) -> void:
	var c := ColorRect.new()
	c.position = r.position
	c.size = r.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = SHIMMER_SHADER
	m.set_shader_parameter("from_top", from_top)
	m.set_shader_parameter("side", side)
	c.material = m
	_heat_layer.add_child(c)


# ------------------------------------------------------------------ per frame

## How cold it is where you are: 1 at the top, fading out across zone 2, 0 below.
func cold_at(p: Vector2) -> float:
	var z := _zone_of(p)
	if z <= 1:
		return 1.0
	if z == 2:
		var x := p.x
		# A side room built out past everything (the tape's Z2-7) is as cold
		# as the room it's off.
		var sec: Dictionary = level.section_at(p)
		if sec.has("off"):
			for s: Dictionary in level.SECTIONS:
				if str(s.id) == str(sec.off):
					x = (float(s.x0) + float(s.x1)) * 8.0
		return clampf(1.0 - inverse_lerp(_zone2_x.x, _zone2_x.y, x), 0.0, 1.0)
	return 0.0


func _process(delta: float) -> void:
	_t += delta
	var pl = GameState.player
	if pl == null or not is_instance_valid(pl):
		return
	var zone: int = GameState.zone
	_heat_layer.visible = zone >= 4
	AudioDirector.set_ambience_lowpass(zone >= 4)
	_breath(pl, delta)
	_condensation(pl, delta)
	_sweat_walls(pl, delta)
	_water_lines(pl, delta)
	queue_redraw()
	if _breath_node != null:
		_breath_node.queue_redraw()


func _breath(pl, delta: float) -> void:
	if pl.running and absf(pl.velocity.x) > 10.0:
		_ran_t = 0.0
	else:
		_ran_t += delta
	var cold := cold_at(pl.global_position)
	_next_puff -= delta
	if _next_puff <= 0.0:
		var ran := _ran_t < RAN_FOR
		_next_puff = _rng.randf_range(0.85, 1.15) * (PUFF_GAP_RAN if ran else PUFF_GAP)
		# Never while you hold your breath (or hide: you're behind a door);
		# never under the water's surface.
		if cold > 0.05 and not pl.holding_breath and not pl.is_hidden and pl.depth_class < 3 and not pl.input_locked:
			var f := float(pl.facing)
			var mouth: Vector2 = pl.global_position + (Vector2(6.0 * f, -24.0) if pl.crouching else Vector2(5.0 * f, -36.0))
			var size := (1.6 if ran else 1.0) * lerpf(0.5, 1.0, cold)
			last_puff_size = size
			puffs_made += 1
			for i in (5 if ran else 3):
				_puffs.append({"p": mouth + Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)),
						"v": Vector2(f * _rng.randf_range(6.0, 12.0) * size, _rng.randf_range(-6.0, -2.0)),
						"age": -float(i) * 0.06, "size": size, "a": cold})
	for i in range(_puffs.size() - 1, -1, -1):
		var p: Dictionary = _puffs[i]
		p.age += delta
		if p.age > 0.0:
			p.p += p.v * delta
			p.v *= 1.0 - 1.6 * delta
		if p.age > 1.4:
			_puffs.remove_at(i)


func _condensation(pl, delta: float) -> void:
	if GameState.zone != 2 and _drips.is_empty():
		return
	# A few drops forming under the pipes near you.
	if GameState.zone == 2 and _drips.size() < 10:
		for p in _drip_pipes:
			if _rng.randf() < delta * 0.5 and absf(p.position.x + _pipe_len(p) * 0.5 - pl.global_position.x) < 360.0:
				var cell := Vector2i(int((p.position.x + 4.0) / 16.0), int((p.position.y + 8.0) / 16.0))
				_drips.append({"x": p.position.x + _rng.randf_range(2.0, _pipe_len(p) - 2.0), "y": p.position.y + 6.0,
						"grow": 0.0, "vy": 0.0, "floor": level._floor_y(cell)})
	for i in range(_drips.size() - 1, -1, -1):
		var d: Dictionary = _drips[i]
		if d.grow < 1.0:
			d.grow += delta * 0.6
		else:
			d.vy += 300.0 * delta
			d.y += d.vy * delta
			if d.y >= d.floor - 1.0:
				if absf(d.x - pl.global_position.x) < 200.0 and _rng.randf() < 0.5:
					AudioDirector.play_at("drip", Vector2(d.x, d.floor), -24.0, 0.2, 300.0)
				_drips.remove_at(i)


func _sweat_walls(pl, delta: float) -> void:
	if GameState.zone < 4:
		_sweat.clear()
		return
	var view := Rect2(pl.global_position - Vector2(330, 190), Vector2(660, 380))
	while _sweat.size() < 36:
		var p := Vector2(_rng.randf_range(view.position.x, view.end.x), _rng.randf_range(view.position.y, view.end.y))
		var cell := Vector2i(int(p.x / 16.0), int(p.y / 16.0))
		if not level._is_open(cell.x, cell.y):
			_sweat.append({"p": Vector2(-99999, 0), "speed": 0.0, "len": 0.0, "dead": true})
			continue
		_sweat.append({"p": p, "speed": _rng.randf_range(1.5, 5.0), "len": _rng.randf_range(2.0, 5.0), "dead": false,
				"floor": level._floor_y(cell)})
	for i in range(_sweat.size() - 1, -1, -1):
		var s: Dictionary = _sweat[i]
		if s.dead or not view.grow(40).has_point(s.p) or s.p.y > float(s.get("floor", 0.0)) - 2.0:
			_sweat.remove_at(i)
			continue
		s.p.y += s.speed * delta


func _water_lines(pl, delta: float) -> void:
	# The first time you step in: W.
	if not stepped_in and pl.depth_class >= 1:
		stepped_in = true
		Narrator.say("water_warm")
	if GameState.zone < 3:
		return
	# Standing at the water's edge, not going in: T.
	var fl = GameState.flood
	var at_edge := false
	if fl != null and pl.depth_class == 0:
		for id in fl.bodies:
			var b: Dictionary = fl.bodies[id]
			if float(b.surface) < float(b.bottom) - 4.0 and (absf(pl.global_position.x - float(b.x0)) < 40.0 or absf(pl.global_position.x - float(b.x1)) < 40.0) \
					and absf(pl.global_position.y - float(b.surface)) < 60.0:
				at_edge = true
	if at_edge and absf(pl.velocity.x) < 5.0:
		_edge_t += delta
		if _edge_t >= EDGE_WAIT:
			Narrator.say("come_get_warm")
	else:
		_edge_t = 0.0
	# Turning back (walking towards the shop) for a while: T.
	if pl.velocity.x < -10.0 and not pl.is_hidden:
		_retreat_t += delta
		if _retreat_t >= RETREAT_TIME:
			Narrator.say("its_nicer_down_here")
	elif pl.velocity.x > 10.0:
		_retreat_t = 0.0


# ------------------------------------------------------------------ draw

func _draw_breath() -> void:
	for p: Dictionary in _puffs:
		if p.age <= 0.0:
			continue
		var k: float = p.age / 1.4
		var r: float = (1.5 + k * 4.0) * float(p.size)
		var a: float = (1.0 - k) * 0.16 * float(p.a)
		_breath_node.draw_circle(p.p, r, Color(0.80, 0.84, 0.90, a))
		_breath_node.draw_circle(p.p + Vector2(r * 0.3, -r * 0.2), r * 0.6, Color(0.86, 0.89, 0.94, a * 0.8))


func _draw() -> void:
	for d: Dictionary in _drips:
		var s := 1.0 + float(d.grow)
		draw_rect(Rect2(Vector2(d.x, d.y), Vector2(1, s)), Color(0.70, 0.80, 0.86, 0.9))
	for s: Dictionary in _sweat:
		if s.dead:
			continue
		# A bead and the wet trail it leaves; lit like the wall, so the torch
		# makes it glisten.
		draw_rect(Rect2(s.p + Vector2(0, -s.len), Vector2(1, s.len)), Color(0.55, 0.42, 0.38, 0.5))
		draw_rect(Rect2(s.p, Vector2(1, 1)), Color(0.95, 0.85, 0.78, 0.9))


## F3: one line.
func debug_line() -> String:
	var pl = GameState.player
	if pl == null:
		return ""
	var cold := cold_at(pl.global_position)
	var feel := "cold" if cold > 0.66 else ("cool" if cold > 0.05 else ("warm" if GameState.zone >= 3 else "neutral"))
	var nearest := ""
	var best := INF
	for g in gauges:
		var d: float = g.global_position.distance_to(pl.global_position)
		if d < best:
			best = d
			nearest = "%d (%d px)" % [g.reading, int(d)]
	return "TEMPERATURE: %s (cold %.2f)  breath fog: %s  nearest gauge: %s%s%s" % [feel, cold,
			("none (holding breath)" if pl.holding_breath else ("every %.1f s%s" % [PUFF_GAP_RAN if _ran_t < RAN_FOR else PUFF_GAP, ", big (ran)" if _ran_t < RAN_FOR else ""])) if cold > 0.05 else "none",
			nearest, "  shimmer + sweat + low-pass on" if GameState.zone >= 4 else "", "  drips %d" % _drips.size() if GameState.zone == 2 else ""]

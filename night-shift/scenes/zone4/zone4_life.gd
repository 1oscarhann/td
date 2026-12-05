extends Node2D
## Zone 4's living systems, all running at once:
##  a) breathing: a ~6 s cycle; the room swells and sinks (a screen-space warp
##     over the level), the camera zooms +-1%, a deep breath you can hear
##  b) heartbeat: ~1 a second; the big vessels bulge along their length, the
##     thin membranes glow red from behind, a tiny camera thump in the last room
##  c) recoil: where the beam hits, the wall flinches away, and eases back
##  d) closing in: soft folds sag down while unlit (the Squeeze); never below
##     crawl height, and the torch pushes them back up
##  e) peristalsis: waves run along the Throat towards the deep end; when one
##     passes you it carries you a little. Against it you're slower, never
##     stopped, and it never carries you into a death
##  f) mucus strands: they stretch as you walk through and snap, wet
##  g) swallowed things: a pipe that turns into an artery, a cable that turns
##     into a nerve, a door, a ladder, shop stock, a fuse box, sinking into the
##     walls; the last gauge (37) half sunk in the Warm Room's wall
##  h) sound: wet steps (player.gd), the heartbeat, the breathing, gurgles,
##     tissue creaking, wet valves; everything muffled in here
##  i) the door behind you swallows shut
##  + the floor: thin smears and small dark pools in low spots, mostly clear
##    or pinkish fluid with blood as the darker accent; drips from the ceiling
##    folds that land and spread; your wet footprints after you step in a pool
##    (they fade over ~20 s); the Thing's drag marks through the pools.
##    No blood anywhere but the floor. The first real gore is the ending's.

var zone4 = null
var level = null

const BREATH_TIME := 6.0
const BEAT_TIME := 1.0
## Closing folds: never closer to the floor than this (crawl height: the
## crouched player is 24 px).
const MIN_CLEAR := 30.0
const FOLD_CLOSE_SPEED := 9.0      # px/s, unlit
const FOLD_OPEN_SPEED := 45.0      # px/s, lit
const WAVE_EVERY := 4.5
const WAVE_SPEED := 70.0
const WAVE_PUSH := 22.0            # px/s while a wave passes you
const PRINT_FADE := 20.0

var breath_t := 0.0
var beat_t := 0.0
var beats := 0
## 0..1: how much the torch is no longer yours (the takeover, part 4). At 1
## the walls stop flinching and start closing in.
var takeover := 0.0
var recoil := 0.0
var hit_uv := Vector2(-1, -1)
var inside := false

var _warp_layer: CanvasLayer
var _warp: ColorRect
var _glow_layer: CanvasLayer
var _glow: Node2D
var _vessels: Node2D
var _floor: Node2D
var _things: Node2D
var _folds: Array = []          # {x0, x1, floor_y, ceil_y, clear, full, body, shape, poly, lit}
var _waves: Array = []          # x positions (the Throat)
var _wave_t := 1.0
var _strands: Array = []        # mucus: {pts, prev, a, b, rest, snapped, t}
var _pools: Array = []          # {x, y, w, blood}
var _smears: Array = []         # {x, y, w}
var _drops: Array = []          # falling {x, y, vy, blood}
var _spots: Array = []          # landed {x, y, r, max, blood, t}
var _prints: Array = []         # {x, y, t, f}
var _drags: Array = []          # {x, y, w, t}
var _in_pool_steps := 0
var _thing_drag_t := 0.0
var _thing_last := Vector2.ZERO
var _drip_t := 2.0
var _gurgle_t := 6.0
var _creak_t := 9.0
var _breath_phase := -1
var _door := {}                  # the swallowing door
var _valves: Array = []         # {x, floor_y, ceil_y, phase, open (0..1), body, cs, node, was_open}
## Valves: open on the breath for this fraction of the cycle (6 s): 3.6 s open,
## 2.4 s shut (passable ~3.3 s of it). Rules: open >= 3 s, at least every 8 s; never closes on you.
const VALVE_OPEN_FRAC := 0.6
var _rng := RandomNumberGenerator.new()
var _radial: Texture2D


func _ready() -> void:
	_rng.seed = 4040
	_radial = LightTextures.radial(64)
	# The warp: over the level, under the post effects (5) and the UI.
	_warp_layer = CanvasLayer.new()
	_warp_layer.layer = 3
	_warp_layer.visible = false
	add_child(_warp_layer)
	_warp = ColorRect.new()
	_warp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_warp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wm := ShaderMaterial.new()
	wm.shader = preload("res://scenes/zone4/zone4_warp.gdshader")
	_warp.material = wm
	_warp_layer.add_child(_warp)
	# Backlit membranes: a glow from behind, over the darkness (like the
	# water's rings), following the camera.
	_glow_layer = CanvasLayer.new()
	_glow_layer.layer = 4
	_glow_layer.follow_viewport_enabled = true
	add_child(_glow_layer)
	_glow = Node2D.new()
	var gm := CanvasItemMaterial.new()
	gm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = gm
	_glow.draw.connect(_draw_glow)
	_glow_layer.add_child(_glow)
	_things = Node2D.new()
	_things.z_index = -8
	_things.draw.connect(_draw_things)
	add_child(_things)
	_vessels = Node2D.new()
	_vessels.z_index = -7
	_vessels.draw.connect(_draw_vessels)
	add_child(_vessels)
	_floor = Node2D.new()
	_floor.z_index = 2
	_floor.draw.connect(_draw_floor)
	add_child(_floor)
	_build_folds()
	_build_strands()
	_build_floor()
	_build_door()
	_build_valves()
	if GameState.player != null and GameState.player.has_signal("stepped"):
		GameState.player.stepped.connect(_on_step)
	GameState.player_caught.connect(func(_b): _on_respawn_soon())


func breath() -> float:
	return 0.5 - 0.5 * cos(breath_t / BREATH_TIME * TAU)


func beat() -> float:
	var ph := fmod(beat_t, BEAT_TIME) / BEAT_TIME
	return exp(-ph * ph / 0.004) + 0.6 * exp(-(ph - 0.18) * (ph - 0.18) / 0.004)


func since_beat() -> float:
	return fmod(beat_t, BEAT_TIME)


# ------------------------------------------------------------------ per frame

func _process(delta: float) -> void:
	var p = GameState.player
	breath_t = fmod(breath_t + delta, BREATH_TIME)
	var before := int(beat_t / BEAT_TIME)
	beat_t += delta
	var beat_now := int(beat_t / BEAT_TIME) != before
	inside = p != null and zone4.contains(p.global_position)
	_warp_layer.visible = inside
	AudioDirector.set_zone4_muffle(inside)
	if p == null:
		return
	if not inside:
		p.zoom_mods.erase("breath")
		p.ext_push = 0.0
		_clear_takeover(p)
		return
	var room: String = zone4.room_at(p.global_position)
	# a) Breathing.
	var br := breath()
	var mat := _warp.material as ShaderMaterial
	mat.set_shader_parameter("breath", br)
	# (Art pass 2: no breathing camera zoom any more. 1 +- 0.01 meant every
	# frame in here was at an in-between zoom, the pixels swimming; the warp
	# shader still breathes the whole view.)
	p.zoom_mods.erase("breath")
	var phase := 0 if breath_t < BREATH_TIME * 0.5 else 1
	if phase != _breath_phase:
		_breath_phase = phase
		var pl = AudioDirector.play_at("breath_in" if phase == 0 else "breath_out", p.global_position + Vector2(0, 60), -6.0, 0.0, 900.0, 0.42)
		if pl != null:
			pl.bus = AudioDirector.AMB_WORLD_BUS
	# b) Heartbeat.
	if beat_now:
		beats += 1
		var vol: float = {"D1": -22.0, "D2": -16.0, "D3": -12.0, "D4": -11.0, "D5": -9.0, "D6": -4.0}.get(room, -14.0)
		AudioDirector.play_at("heartbeat", p.global_position + Vector2(0, 50), vol, 0.0, 900.0, 0.7)
		if room == "D6":
			p.shake(0.6, 0.08)                        # the last room: you feel it
	# c) Recoil from the beam (until the torch isn't yours).
	_update_takeover(p, delta, room, mat)
	_update_recoil(p, delta, mat)
	# d) Closing folds.
	_update_folds(p, delta)
	# e) Peristalsis (the Throat).
	_update_waves(p, delta, room)
	# f) Strands.
	_update_strands(p, delta)
	# The floor: drips, prints, drag marks.
	_update_floor(p, delta)
	# i) The door.
	_update_door(p, delta)
	_update_valves(p, delta)
	# h) Sounds now and then: gurgles deep in it, tissue creaking.
	_gurgle_t -= delta
	if _gurgle_t <= 0.0:
		_gurgle_t = _rng.randf_range(5.0, 11.0)
		AudioDirector.play_at("gurgle", p.global_position + Vector2(_rng.randf_range(-260, 260), _rng.randf_range(-40, 60)), -14.0, 0.15, 700.0, 0.7)
	_creak_t -= delta
	if _creak_t <= 0.0:
		_creak_t = _rng.randf_range(7.0, 15.0)
		AudioDirector.play_at("creak", p.global_position + Vector2(_rng.randf_range(-200, 200), -40), -18.0, 0.1, 600.0, 0.45)
	_glow.queue_redraw()
	_vessels.queue_redraw()
	_floor.queue_redraw()
	_things.queue_redraw()


# ------------------------------------------------------------------ c) recoil

func _update_recoil(p, delta: float, mat: ShaderMaterial) -> void:
	var torch = p.torch
	var want := 0.0
	if torch.is_on and takeover < 0.6:
		var from: Vector2 = torch.global_position
		var dir: Vector2 = torch.get_aim_direction()
		var to: Vector2 = from + dir * float(torch.cone_length) * 0.95
		var q := PhysicsRayQueryParameters2D.create(from, to, GameState.LAYER_WORLD)
		var hit := get_world_2d().direct_space_state.intersect_ray(q)
		var at: Vector2 = hit.position if not hit.is_empty() else to
		var screen := get_viewport().get_canvas_transform() * at
		hit_uv = screen / get_viewport().get_visible_rect().size
		want = 1.0 - takeover / 0.6
	# It flinches fast and eases back slowly.
	recoil = move_toward(recoil, want, delta * (5.0 if want > recoil else 0.7))
	mat.set_shader_parameter("hit", hit_uv)
	mat.set_shader_parameter("recoil", recoil)


# ------------------------------------------------------------------ d) closing folds

func _build_folds() -> void:
	for d: Dictionary in level.zone4_decor:
		if d.type != "closing":
			continue
		var cell: Vector2i = d.cell
		var x0 := float(cell.x) * 16.0
		var x1 := float(int(d.to_x) + 1) * 16.0
		var floor_y: float = level._floor_y(cell)
		var ceil_y: float = level._ceiling_y(cell)
		# The folds stop you but not the Thing: it squeezes under them (its
		# own layer, which only the player collides with).
		var body := StaticBody2D.new()
		body.collision_layer = GameState.LAYER_FLESH
		body.collision_mask = 0
		var cs := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		cs.shape = shape
		body.add_child(cs)
		add_child(body)
		# The fold: the Ribs' lining (a different tissue to the wall behind it,
		# so it reads as a mass hanging in front), darker and redder, lit.
		var poly := Polygon2D.new()
		# (Art pass 2: a small tiling lining; the room art is one big canvas now.)
		poly.texture = load("res://art/zone4/lining_D5.tres")
		poly.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		poly.color = Color(0.78, 0.5, 0.56)
		poly.z_index = 1
		add_child(poly)
		# Its underside: a dark crease and a wet, glossy lip catching the torch.
		var crease := Line2D.new()
		crease.width = 4.0
		crease.default_color = Color(0.16, 0.03, 0.06)
		crease.z_index = 1
		add_child(crease)
		var lip := Line2D.new()
		lip.width = 1.5
		lip.default_color = Color(0.98, 0.8, 0.82, 0.85)
		lip.z_index = 1
		add_child(lip)
		var f := {"x0": x0, "x1": x1, "floor_y": floor_y, "ceil_y": ceil_y, "full": floor_y - ceil_y,
				"clear": floor_y - ceil_y, "body": body, "cs": cs, "shape": shape, "poly": poly,
				"crease": crease, "lip": lip, "lit": false, "ph": _rng.randf() * TAU}
		_folds.append(f)
		_apply_fold(f)


## Is the torch beam on this fold (its sagging underside, in range, in sight)?
func _fold_lit(f: Dictionary, p) -> bool:
	var torch = p.torch
	if not torch.is_on or takeover >= 1.0:
		return false
	var from: Vector2 = torch.global_position
	var aim: Vector2 = torch.get_aim_direction()
	for k in 5:
		var pt := Vector2(lerpf(f.x0 + 6.0, f.x1 - 6.0, k / 4.0), f.floor_y - f.clear - 2.0)
		var v := pt - from
		if v.length() > torch.cone_length * 1.05:
			continue
		if absf(v.angle_to(aim)) > deg_to_rad(torch.cone_angle_deg * 0.5 + 4.0):
			continue
		return true
	return false


func _update_folds(p, delta: float) -> void:
	for f: Dictionary in _folds:
		f.lit = _fold_lit(f, p)
		var px: float = p.global_position.x
		var under: bool = px > f.x0 - 8.0 and px < f.x1 + 8.0
		var floor_min := MIN_CLEAR
		if under:
			# It presses down on you but never into you: standing, it stops at
			# your head; crouched, at crawl height. Never below MIN_CLEAR.
			floor_min = maxf(MIN_CLEAR, (24.0 if p.crouching else 42.0) + 2.0)
		var target: float = f.full if f.lit else floor_min
		var rate := FOLD_OPEN_SPEED if target > f.clear else FOLD_CLOSE_SPEED
		f.clear = move_toward(f.clear, target, rate * delta)
		if f.clear < floor_min and target >= floor_min:
			f.clear = floor_min
		_apply_fold(f)


func _apply_fold(f: Dictionary) -> void:
	var h: float = f.full - f.clear
	var shape: RectangleShape2D = f.shape
	shape.size = Vector2(f.x1 - f.x0, maxf(1.0, h))
	f.cs.position = Vector2((f.x0 + f.x1) * 0.5, f.ceil_y + maxf(1.0, h) * 0.5)
	f.cs.disabled = h < 2.0
	# The hanging fold: a soft, sagging underside, lumpy, breathing.
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var bottom: float = f.ceil_y + h
	var n := 14
	pts.append(Vector2(f.x0 - 4.0, f.ceil_y))
	pts.append(Vector2(f.x1 + 4.0, f.ceil_y))
	for i in range(n, -1, -1):
		var u := float(i) / float(n)
		var x := lerpf(f.x1 + 4.0, f.x0 - 4.0, 1.0 - u)
		var sag := sin(u * PI) * 6.0 + sin(u * 11.0 + f.ph + breath_t) * 2.0
		pts.append(Vector2(x, bottom + sag * clampf(h / 20.0, 0.0, 1.0)))
	for pt in pts:
		uvs.append(Vector2(pt.x - f.x0 + 40.0, (pt.y - f.ceil_y) * 1.6))
	f.poly.polygon = pts
	f.poly.uv = uvs
	var under := pts.slice(2)
	var lip := PackedVector2Array()
	for q in under:
		lip.append(q + Vector2(0, -2.0))
	f.crease.points = under
	f.lip.points = lip
	f.crease.visible = h > 3.0
	f.lip.visible = h > 3.0


# ------------------------------------------------------------------ e) peristalsis

func _update_waves(p, delta: float, room: String) -> void:
	var r: Rect2 = zone4.room_rect("D2")
	if r.size.x <= 0.0:
		return
	_wave_t -= delta
	if _wave_t <= 0.0:
		_wave_t = WAVE_EVERY
		_waves.append(r.position.x)
	for i in range(_waves.size() - 1, -1, -1):
		_waves[i] += WAVE_SPEED * delta
		if _waves[i] > r.end.x:
			_waves.remove_at(i)
	if room != "D2" or p.input_locked:
		return
	for wx in _waves:
		if absf(p.global_position.x - wx) < 28.0:
			# It carries you along (towards the deep end): gently.
			p.ext_push = maxf(p.ext_push, WAVE_PUSH)
			if absf(p.global_position.x - wx) < 3.0:
				AudioDirector.play_at("gurgle", p.global_position + Vector2(0, -10), -16.0, 0.1, 300.0, 1.1)


# ------------------------------------------------------------------ f) mucus strands

func _build_strands() -> void:
	var specs := {"D2": [0.2, 0.62], "D3": [0.45, 0.7], "D5": [0.12, 0.55, 0.9], "D6": [0.4]}
	for id: String in specs:
		var r: Rect2 = zone4.room_rect(id)
		if r.size.x <= 0.0:
			continue
		for f in specs[id]:
			var x := r.position.x + r.size.x * float(f)
			var top := r.position.y + 2.0
			var bot := r.end.y
			if id == "D3":
				top = bot - 90.0                       # (from a low fold, not the vault)
			var pts := PackedVector2Array()
			var n := 9
			for i in n:
				pts.append(Vector2(x + sin(i * 0.9) * 2.0, lerpf(top, bot, float(i) / float(n - 1))))
			_strands.append({"pts": pts, "prev": pts.duplicate(), "rest": (bot - top) / float(n - 1),
					"snapped": false, "cut": -1, "t": 0.0, "x": x})


func _update_strands(p, delta: float) -> void:
	var px: float = p.global_position.x
	var py: float = p.global_position.y
	for s: Dictionary in _strands:
		var pts: PackedVector2Array = s.pts
		var prev: PackedVector2Array = s.prev
		var n := pts.size()
		# You walk into it: it catches on you (the points at your height) and
		# stretches as you go, until it snaps.
		if not s.snapped and not s.get("hooked", false) and absf(px - float(s.x)) < 5.0 and not p.input_locked:
			s["hooked"] = true
		for i in n:
			var pinned: bool = (i == 0) or (i == n - 1 and not s.snapped)
			if pinned:
				continue
			var v := (pts[i] - prev[i]) * 0.94
			prev[i] = pts[i]
			pts[i] += v + Vector2(0, 400.0) * delta * delta
		for _it in 4:
			for i in range(n - 1):
				if s.snapped and i == s.cut:
					continue
				var a := pts[i]
				var b := pts[i + 1]
				var d := b - a
				var len := d.length()
				if len < 0.001:
					continue
				var diff: float = (len - float(s.rest)) / len * 0.5
				var a_pin: bool = i == 0
				var b_pin: bool = i + 1 == n - 1 and not s.snapped
				if not a_pin:
					pts[i] += d * diff * (2.0 if b_pin else 1.0)
				if not b_pin:
					pts[i + 1] -= d * diff * (2.0 if a_pin else 1.0)
		if s.get("hooked", false) and not s.snapped:
			for i in range(1, n - 1):
				if pts[i].y > py - 38.0 and pts[i].y < py - 6.0:
					pts[i].x = px - float(p.facing) * 3.0
			if absf(px - float(s.x)) > 26.0:
				s.snapped = true
				s.hooked = false
				s.cut = n / 2
				AudioDirector.play_at("mucus_snap", pts[s.cut], -6.0, 0.1, 400.0)
		s.pts = pts
		s.prev = prev


# ------------------------------------------------------------------ the floor

func _build_floor() -> void:
	var counts := {"D1": 1, "D2": 4, "D3": 5, "D4": 3, "D5": 5, "D6": 4}
	for id: String in counts:
		var r: Rect2 = zone4.room_rect(id)
		if r.size.x <= 0.0:
			continue
		for i in counts[id]:
			var x := r.position.x + r.size.x * (float(i) + _rng.randf_range(0.2, 0.8)) / float(counts[id])
			if id == "D1":
				x = r.position.x + r.size.x * 0.85
			var y: float = level._floor_y(Vector2i(int(x / 16.0), int((r.end.y - 8.0) / 16.0)))
			_pools.append({"x": x, "y": y, "w": _rng.randf_range(10.0, 26.0), "blood": _rng.randf() < 0.45})
			if _rng.randf() < 0.7:
				_smears.append({"x": x + _rng.randf_range(-60.0, 60.0), "y": y, "w": _rng.randf_range(18.0, 50.0)})


func _on_step(pos: Vector2) -> void:
	if not inside:
		return
	# The Warm Room's floor has your feet: every step sucks free.
	if takeover > 0.1:
		AudioDirector.play_at("wet_step", pos, 2.0 + 4.0 * takeover, 0.05, 300.0, 0.55 - 0.15 * takeover)
		if randf() < 0.3 + 0.5 * takeover:
			AudioDirector.play_at("mucus_snap", pos + Vector2(0, -4), -10.0 + 4.0 * takeover, 0.1, 300.0, 0.5)
	for pl: Dictionary in _pools:
		if absf(pos.x - float(pl.x)) < float(pl.w) * 0.5 + 2.0 and absf(pos.y - float(pl.y)) < 6.0:
			_in_pool_steps = 7 if pl.blood else 4
	if _in_pool_steps > 0:
		_in_pool_steps -= 1
		var p = GameState.player
		_prints.append({"x": pos.x + float(p.facing) * 2.0, "y": pos.y, "t": 0.0, "f": p.facing, "s": float(_in_pool_steps) / 7.0})


func _update_floor(p, delta: float) -> void:
	# A drip from a ceiling fold near you now and then: it falls, lands, spreads.
	_drip_t -= delta
	if _drip_t <= 0.0:
		_drip_t = _rng.randf_range(1.8, 4.5)
		var x: float = p.global_position.x + _rng.randf_range(-220.0, 220.0)
		var cell := Vector2i(int(x / 16.0), int((p.global_position.y - 30.0) / 16.0))
		if level._is_open(cell.x, cell.y):
			_drops.append({"x": x, "y": level._ceiling_y(cell) + 2.0, "vy": 0.0, "floor": level._floor_y(cell), "blood": _rng.randf() < 0.3})
	for i in range(_drops.size() - 1, -1, -1):
		var d: Dictionary = _drops[i]
		d.vy += 420.0 * delta
		d.y += d.vy * delta
		if d.y >= d.floor - 1.0:
			_spots.append({"x": d.x, "y": d.floor, "r": 0.5, "max": _rng.randf_range(2.0, 4.5), "blood": d.blood, "t": 0.0})
			if absf(d.x - p.global_position.x) < 160.0:
				AudioDirector.play_at("drip", Vector2(d.x, d.floor), -22.0, 0.2, 260.0, 0.8)
			_drops.remove_at(i)
	for i in range(_spots.size() - 1, -1, -1):
		var s: Dictionary = _spots[i]
		s.t += delta
		s.r = minf(float(s.max), float(s.r) + delta * 0.6)            # it spreads, slowly
		if s.t > 60.0:
			_spots.remove_at(i)
	if _spots.size() > 40:
		_spots.remove_at(0)
	for i in range(_prints.size() - 1, -1, -1):
		_prints[i].t += delta
		if _prints[i].t > PRINT_FADE:
			_prints.remove_at(i)
	# The Thing drags through the pools and leaves the marks.
	var th = level.thing
	if th != null and is_instance_valid(th) and th.visible and zone4.contains(th.global_position):
		var tp: Vector2 = th.global_position
		for pl: Dictionary in _pools:
			if absf(tp.x - float(pl.x)) < float(pl.w) * 0.5 + 6.0 and absf(tp.y - float(pl.y)) < 10.0:
				_thing_drag_t = 4.0
		if _thing_drag_t > 0.0:
			_thing_drag_t -= delta
			if tp.distance_to(_thing_last) > 5.0:
				_drags.append({"x": tp.x, "y": level._floor_y(Vector2i(int(tp.x / 16.0), int((tp.y - 8.0) / 16.0))), "w": 6.0, "t": 0.0, "a": _thing_drag_t / 4.0})
				_thing_last = tp
		for d: Dictionary in _drags:
			d.t += delta
	if _drags.size() > 160:
		_drags.remove_at(0)


func _draw_floor() -> void:
	var gloss := Color(1.0, 0.95, 0.95, 0.75)
	for s: Dictionary in _smears:
		_floor.draw_rect(Rect2(float(s.x) - float(s.w) * 0.5, float(s.y) - 1.0, float(s.w), 1.0), Color(0.28, 0.03, 0.06, 0.35))
	for pl: Dictionary in _pools:
		var x: float = pl.x
		var y: float = pl.y
		var w: float = pl.w
		# Mostly clear / pinkish fluid; blood the darker accent.
		_floor.draw_rect(Rect2(x - w * 0.5, y - 1.0, w, 2.0), Color(0.72, 0.46, 0.5, 0.45))
		if pl.blood:
			_floor.draw_rect(Rect2(x - w * 0.3, y - 1.0, w * 0.6, 2.0), Color(0.26, 0.01, 0.04, 0.9))
		_floor.draw_rect(Rect2(x - w * 0.2, y - 1.0, maxf(2.0, w * 0.15), 1.0), gloss)
	for s: Dictionary in _spots:
		var c := Color(0.3, 0.01, 0.04, 0.85) if s.blood else Color(0.75, 0.5, 0.55, 0.5)
		var a: float = clampf(1.0 - (float(s.t) - 40.0) / 20.0, 0.0, 1.0)
		c.a *= a
		_floor.draw_rect(Rect2(float(s.x) - float(s.r), float(s.y) - 1.0, float(s.r) * 2.0, 1.0), c)
	for pr: Dictionary in _prints:
		var a: float = (1.0 - float(pr.t) / PRINT_FADE) * (0.4 + 0.6 * float(pr.s))
		_floor.draw_rect(Rect2(float(pr.x) - 2.0, float(pr.y) - 1.0, 4.0, 1.0), Color(0.35, 0.03, 0.06, 0.6 * a))
	for d: Dictionary in _drags:
		var a: float = clampf(1.0 - float(d.t) / 90.0, 0.0, 1.0) * float(d.a)
		_floor.draw_rect(Rect2(float(d.x) - float(d.w) * 0.5, float(d.y) - 1.0, float(d.w), 1.0), Color(0.3, 0.02, 0.05, 0.7 * a))
	for d: Dictionary in _drops:
		_floor.draw_rect(Rect2(float(d.x), float(d.y), 1.0, 2.0), Color(0.3, 0.02, 0.05, 0.9) if d.blood else Color(0.85, 0.7, 0.72, 0.8))
	for s: Dictionary in _strands:
		var pts: PackedVector2Array = s.pts
		for i in range(pts.size() - 1):
			if s.snapped and i == s.cut:
				continue
			_floor.draw_line(pts[i], pts[i + 1], Color(0.85, 0.7, 0.72, 0.55), 1.0)


# ------------------------------------------------------------------ b) vessels, membranes

func _draw_vessels() -> void:
	var sb := since_beat()
	if sb > 0.7:
		return
	var k := sb / 0.7
	for id: String in zone4.rooms:
		var d: Dictionary = zone4.room_data(id)
		var r: Rect2 = zone4.room_rect(id)
		if d.is_empty() or not _near(r):
			continue
		for v in d.get("vessels", []):
			var pts: Array = v.pts
			if pts.size() < 3:
				continue
			# The bulge travels the vessel's length on each beat.
			var idx := int(k * float(pts.size() - 1))
			var a: Array = pts[idx]
			var rad: float = float(a[2]) if a.size() > 2 else float(v.r)
			var c := r.position + Vector2(float(a[0]), float(a[1]))
			var fade := sin(k * PI)
			_vessels.draw_circle(c, rad * 1.5, Color(0.62, 0.14, 0.18, 0.55 * fade))
			_vessels.draw_circle(c + Vector2(-rad * 0.3, -rad * 0.4), rad * 0.6, Color(1.0, 0.8, 0.8, 0.35 * fade))


func _draw_glow() -> void:
	var b := beat()
	for id: String in zone4.rooms:
		var d: Dictionary = zone4.room_data(id)
		var r: Rect2 = zone4.room_rect(id)
		if d.is_empty() or not _near(r):
			continue
		for m in d.get("membranes", []):
			var c := r.position + Vector2(float(m.x), float(m.y))
			var s := Vector2(float(m.rx), float(m.ry)) * 2.6
			var a := 0.10 + 0.22 * b
			_glow.draw_texture_rect(_radial, Rect2(c - s, s * 2.0), false, Color(0.6, 0.07, 0.05, a))
	# The Warm Room glows most.
	var r6: Rect2 = zone4.room_rect("D6")
	if r6.size.x > 0.0 and _near(r6):
		var c6 := r6.get_center()
		_glow.draw_texture_rect(_radial, Rect2(c6 - r6.size * 0.7, r6.size * 1.4), false, Color(0.4, 0.05, 0.03, 0.06 + 0.08 * b))


func _near(r: Rect2) -> bool:
	var p = GameState.player
	return p != null and p.global_position.x > r.position.x - 500.0 and p.global_position.x < r.end.x + 500.0


# ------------------------------------------------------------------ g) swallowed things

func _draw_things() -> void:
	var tissue := Color(0.46, 0.13, 0.17)
	var rim := Color(0.78, 0.42, 0.46)
	# The pipe from upstairs runs along the Threshold's ceiling into the
	# flesh, and comes out the other side as an artery.
	var r1: Rect2 = zone4.room_rect("D1")
	var r2: Rect2 = zone4.room_rect("D2")
	if r1.size.x > 0.0 and _near(r1.merge(r2)):
		var y := r1.position.y + 7.0
		var x_turn := r1.end.x - 70.0
		_things.draw_line(Vector2(r1.position.x + 30.0, y), Vector2(x_turn, y), Color(0.32, 0.33, 0.34), 5.0)
		_things.draw_line(Vector2(r1.position.x + 30.0, y - 1.5), Vector2(x_turn, y - 1.5), Color(0.55, 0.56, 0.56), 1.0)
		for k in 6:                                       # where it goes in: the lips
			var lx := x_turn + float(k) * 3.0
			_things.draw_line(Vector2(lx, y - 5.0 + k % 2), Vector2(lx, y + 5.0 - k % 2), tissue, 3.0)
		var pulse := sin(clampf(since_beat() / 0.6, 0.0, 1.0) * PI)
		var ay := y
		var prev := Vector2(x_turn + 18.0, ay)
		var x := prev.x
		while x < r2.end.x - 20.0:
			x += 12.0
			ay = y + sin(x * 0.02) * 4.0 + (r2.position.y - r1.position.y) * clampf((x - r2.position.x) / 60.0, 0.0, 1.0)
			var nxt := Vector2(x, ay)
			_things.draw_line(prev, nxt, Color(0.6, 0.1, 0.13), 5.0 + pulse * 1.0)
			_things.draw_line(prev + Vector2(0, -1.5), nxt + Vector2(0, -1.5), Color(0.85, 0.35, 0.36), 1.0)
			prev = nxt
		# The cable that becomes a nerve: grey and straight, then pale and knotted.
		var cy := r1.end.y - 26.0
		_things.draw_line(Vector2(r1.position.x + 50.0, cy), Vector2(r1.end.x - 40.0, cy), Color(0.12, 0.12, 0.13), 2.0)
		var nx := r1.end.x - 40.0
		var np := Vector2(nx, cy)
		while nx < r2.position.x + r2.size.x * 0.6:
			nx += 10.0
			var q := Vector2(nx, cy + sin(nx * 0.05) * 3.0 - 6.0 * clampf((nx - r2.position.x) / 80.0, 0.0, 1.0))
			_things.draw_line(np, q, Color(0.86, 0.8, 0.6, 0.9), 1.0)
			if int(nx) % 60 < 10:
				_things.draw_circle(q, 2.0, Color(0.9, 0.84, 0.62))
			np = q
	# Half-digested things sinking into the walls.
	_sunk("D3", 0.82, 54.0, func(c: Vector2):
		_things.draw_set_transform(c, deg_to_rad(9.0), Vector2.ONE)
		_things.draw_rect(Rect2(-12, -22, 24, 44), Color(0.33, 0.24, 0.17))      # a door
		_things.draw_rect(Rect2(-9, -18, 18, 14), Color(0.27, 0.19, 0.13))
		_things.draw_rect(Rect2(6, 0, 2, 2), Color(0.6, 0.55, 0.4))
		_things.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE), tissue, rim, Vector2(14, 6))
	_sunk("D4", 0.88, 40.0, func(c: Vector2):
		_things.draw_set_transform(c, deg_to_rad(-28.0), Vector2.ONE)
		_things.draw_line(Vector2(-4, -26), Vector2(-4, 26), Color(0.4, 0.4, 0.38), 2.0)   # a ladder
		_things.draw_line(Vector2(5, -26), Vector2(5, 26), Color(0.4, 0.4, 0.38), 2.0)
		for k in 6:
			_things.draw_line(Vector2(-4, -22 + k * 9), Vector2(5, -22 + k * 9), Color(0.45, 0.45, 0.42), 1.0)
		_things.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE), tissue, rim, Vector2(10, 14))
	_sunk("D5", 0.7, 22.0, func(c: Vector2):
		_things.draw_rect(Rect2(c + Vector2(-10, -6), Vector2(9, 12)), Color(0.75, 0.62, 0.2))   # crisps
		_things.draw_rect(Rect2(c + Vector2(-9, -3), Vector2(7, 3)), Color(0.8, 0.2, 0.15))
		_things.draw_rect(Rect2(c + Vector2(3, -4), Vector2(5, 9)), Color(0.55, 0.58, 0.62))     # a can
		_things.draw_rect(Rect2(c + Vector2(3, -4), Vector2(5, 2)), Color(0.75, 0.78, 0.8)), tissue, rim, Vector2(4, 6))
	_sunk("D6", 0.62, 60.0, func(c: Vector2):
		_things.draw_rect(Rect2(c + Vector2(-11, -14), Vector2(22, 28)), Color(0.42, 0.43, 0.44))   # the fuse box
		_things.draw_rect(Rect2(c + Vector2(-9, -12), Vector2(18, 24)), Color(0.34, 0.35, 0.36))
		_things.draw_rect(Rect2(c + Vector2(-7, -9), Vector2(14, 3)), Color(0.75, 0.7, 0.2))
		TinyFont.draw_centered(_things, c.x, c.y - 5.0, "FUSES", Color(0.1, 0.1, 0.1)), tissue, rim, Vector2(12, 10))


## Something sinking into a room's wall at (fx of its width, y above the
## floor): drawn, then lips of tissue grown over its lower part.
func _sunk(id: String, fx: float, up: float, draw_thing: Callable, tissue: Color, rim: Color, sink: Vector2) -> void:
	var r: Rect2 = zone4.room_rect(id)
	if r.size.x <= 0.0 or not _near(r):
		return
	var c := Vector2(r.position.x + r.size.x * fx, r.end.y - up)
	draw_thing.call(c)
	var pts := PackedVector2Array()
	for i in 12:
		var a := float(i) / 11.0 * PI
		var rr := 1.0 + 0.15 * sin(float(i) * 2.3)
		pts.append(c + Vector2(cos(a) * (sink.x + 14.0) * rr, sink.y + sin(a) * 10.0 * rr))
	pts.append(c + Vector2(-(sink.x + 14.0), sink.y))
	_things.draw_colored_polygon(pts, tissue)
	for i in range(1, 6):
		_things.draw_line(pts[i - 1], pts[i], rim, 1.0)


# ------------------------------------------------------------------ i) the door

func _build_door() -> void:
	for d: Dictionary in level.zone4_decor:
		if d.type == "swallow_door":
			var cell: Vector2i = d.cell
			_door = {"x": float(cell.x) * 16.0 + 8.0, "y": level._floor_y(cell), "t": -1.0, "done": false}
	if not _door.is_empty():
		var n := Node2D.new()
		n.z_index = -6
		n.draw.connect(_draw_door.bind(n))
		add_child(n)
		_door["node"] = n


func _update_door(p, delta: float) -> void:
	if _door.is_empty():
		return
	if _door.t < 0.0 and p.global_position.x > float(_door.x) + 34.0 and not _door.done:
		_door.t = 0.0
		AudioDirector.play_at("gulp", Vector2(_door.x, float(_door.y) - 20.0), 2.0, 0.0, 700.0, 0.5)
		AudioDirector.play_at("creak", Vector2(_door.x, float(_door.y) - 20.0), -6.0, 0.0, 700.0, 0.4)
	if _door.t >= 0.0 and not _door.done:
		_door.t = float(_door.t) + delta
		if _door.t >= 1.6:
			_door.done = true
	_door.node.queue_redraw()


## The way you came in: a doorway in the brick. When you're through, lips of
## flesh close over it from above and below, like a throat swallowing, and
## leave a puckered seam.
func _draw_door(n: Node2D) -> void:
	var x: float = _door.x
	var y: float = _door.y
	var w := 18.0
	var h := 40.0
	n.draw_rect(Rect2(x - w * 0.5 - 3.0, y - h - 3.0, w + 6.0, h + 3.0), Color(0.3, 0.24, 0.2))    # the brick frame
	n.draw_rect(Rect2(x - w * 0.5, y - h, w, h), Color(0.04, 0.03, 0.03))                          # the dark doorway
	var k := 1.0 if _door.done else (clampf(float(_door.t) / 1.6, 0.0, 1.0) if _door.t >= 0.0 else 0.0)
	if k <= 0.0:
		return
	# A swallow: it closes from the top first, a beat later from below, and
	# meets two thirds of the way down.
	var top_k := clampf(k * 1.3, 0.0, 1.0)
	var bot_k := clampf((k - 0.2) * 1.4, 0.0, 1.0)
	var meet := y - h * 0.34
	var top_edge := lerpf(y - h, meet, ease(top_k, 0.4))
	var bot_edge := lerpf(y, meet, ease(bot_k, 0.4))
	var fl := Color(0.5, 0.15, 0.19)
	n.draw_rect(Rect2(x - w * 0.5 - 2.0, y - h - 2.0, w + 4.0, top_edge - (y - h) + 2.0), fl)
	n.draw_rect(Rect2(x - w * 0.5 - 2.0, bot_edge, w + 4.0, y - bot_edge), fl)
	n.draw_line(Vector2(x - w * 0.5, top_edge), Vector2(x + w * 0.5, top_edge), Color(0.82, 0.48, 0.5), 1.0)
	n.draw_line(Vector2(x - w * 0.5, bot_edge), Vector2(x + w * 0.5, bot_edge), Color(0.82, 0.48, 0.5), 1.0)
	if _door.done:
		for i in 7:                                      # the pucker
			var a := float(i) / 7.0 * TAU
			n.draw_line(Vector2(x, meet), Vector2(x, meet) + Vector2(cos(a), sin(a) * 0.6) * 8.0, Color(0.3, 0.06, 0.09), 1.0)


# ------------------------------------------------------------------ the valves (D4)

func _build_valves() -> void:
	for d: Dictionary in level.zone4_decor:
		if d.type != "valve":
			continue
		var cell: Vector2i = d.cell
		var x := float(cell.x) * 16.0 + 8.0
		var body := StaticBody2D.new()
		body.collision_layer = GameState.LAYER_WORLD
		body.collision_mask = 0
		var cs := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		var floor_y: float = level._floor_y(cell)
		var ceil_y: float = level._ceiling_y(cell)
		shape.size = Vector2(12.0, floor_y - ceil_y)
		cs.shape = shape
		cs.position = Vector2(x, (floor_y + ceil_y) * 0.5)
		body.add_child(cs)
		add_child(body)
		var node := Node2D.new()
		node.z_index = -6
		add_child(node)
		var v := {"x": x, "floor_y": floor_y, "ceil_y": ceil_y, "phase": float(d.get("phase", 0.0)),
				"open": 0.0, "body": body, "cs": cs, "node": node, "was_open": false, "open_since": -1.0, "shut_since": 0.0}
		node.draw.connect(_draw_valve.bind(node, v))
		_valves.append(v)


## Should this valve be open now (on the breath)?
func valve_wants_open(v: Dictionary) -> bool:
	var ph := fposmod(breath_t / BREATH_TIME - float(v.phase), 1.0)
	return ph < VALVE_OPEN_FRAC


func _update_valves(p, delta: float) -> void:
	for v: Dictionary in _valves:
		var want := valve_wants_open(v)
		# Never closes on you: someone in the doorway keeps it open.
		var in_door: bool = absf(p.global_position.x - float(v.x)) < 14.0
		if not want and in_door and float(v.open) > 0.3:
			want = true
		var target := 1.0 if want else 0.0
		v.open = move_toward(float(v.open), target, delta / 0.6)
		var is_open: bool = float(v.open) > 0.75
		v.cs.disabled = is_open
		if is_open and not v.was_open:
			AudioDirector.play_at("wet_valve", Vector2(v.x, float(v.floor_y) - 40.0), -4.0, 0.1, 700.0)
		v.was_open = is_open
		v.node.queue_redraw()


## A sphincter: radial folds of muscle round an opening that squeezes shut.
func _draw_valve(n: Node2D, v: Dictionary) -> void:
	var x: float = v.x
	var top: float = v.ceil_y
	var bot: float = v.floor_y
	var c := Vector2(x, (top + bot) * 0.5)
	var ry := (bot - top) * 0.5
	var rx := 14.0
	var o: float = ease(float(v.open), 0.6)
	# The ring of muscle.
	n.draw_set_transform(c, 0.0, Vector2(rx / ry, 1.0))
	n.draw_circle(Vector2.ZERO, ry + 4.0, Color(0.42, 0.11, 0.15))
	n.draw_circle(Vector2.ZERO, ry, Color(0.62, 0.2, 0.24))
	# The opening: dark, wet-rimmed.
	var hole := ry * o * 0.86
	if hole > 1.0:
		n.draw_circle(Vector2.ZERO, hole, Color(0.05, 0.01, 0.02))
	# Radial folds, twisting as it closes.
	for i in 16:
		var a := float(i) / 16.0 * TAU + (1.0 - o) * 0.6
		var r0 := maxf(hole, 2.0)
		var p0 := Vector2(cos(a), sin(a)) * r0
		var p1 := Vector2(cos(a + 0.25 * (1.0 - o)), sin(a + 0.25 * (1.0 - o))) * (ry + 2.0)
		n.draw_line(p0, p1, Color(0.3, 0.05, 0.08), 2.0)
		n.draw_line(p0 + Vector2(1, -1), p1 + Vector2(1, -1), Color(0.85, 0.5, 0.52, 0.6), 1.0)
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ------------------------------------------------------------------ the torch takeover (part 4)
## The Squeeze: the beam starts to lag (0.05 s -> 0.3 s across the room).
## The Warm Room: it stops being yours. The mouse counts for less and less
## (100% -> 0% by the end), the beam drifts to the walls on its own with a
## puppet's jerks, the walls stop flinching and close in, the floor grips your
## feet. W fights it: "torch", "its not me", "cant".
const LAG_FROM := 0.05
const LAG_TO := 0.3
const GRIP_MIN := 0.4
var _ending_x := -1.0
var _drift_to := Vector2(-1, -0.6)
var _drift_t := 0.0
var _said := {}
var takeover_debug := ""


func _update_takeover(p, delta: float, room: String, mat: ShaderMaterial) -> void:
	var torch = p.torch
	if torch == null:
		return
	if _ending_x < 0.0:
		for t in level.triggers.get_children():
			if t is LevelTrigger and t.event_name == "ending":
				_ending_x = t.global_position.x
	var lag := 0.0
	var tk := 0.0
	var px: float = p.global_position.x
	if room == "D5":
		var r: Rect2 = zone4.room_rect("D5")
		lag = lerpf(LAG_FROM, LAG_TO, clampf((px - r.position.x) / r.size.x, 0.0, 1.0))
	elif room == "D6":
		var r6: Rect2 = zone4.room_rect("D6")
		lag = LAG_TO
		var end_x: float = _ending_x if _ending_x > 0.0 else r6.end.x - 160.0
		tk = clampf((px - r6.position.x) / maxf(1.0, end_x - r6.position.x), 0.0, 1.0)
	# The ending scripts the arm itself: leave it be.
	if bool(get_meta("ending", false)):
		return
	torch.takeover_lag = lag
	torch.takeover = tk
	takeover = tk
	# Where it wants the light: the walls. Above, below, behind; a new place
	# every second or two, and it gets there in its own time.
	if tk > 0.0:
		_drift_t -= delta
		if _drift_t <= 0.0:
			_drift_t = randf_range(1.0, 2.4)
			var picks := [Vector2(-0.4, -1.0), Vector2(0.3, -1.0), Vector2(-1.0, -0.3), Vector2(-1.0, 0.4), Vector2(0.2, 1.0), Vector2(-0.6, 0.9)]
			_drift_to = picks[randi() % picks.size()].normalized()
		var cur: Vector2 = torch.takeover_dir if torch.takeover_dir != Vector2.ZERO else Vector2(float(p.facing), 0.0)
		torch.takeover_dir = Vector2.from_angle(lerp_angle(cur.angle(), _drift_to.angle(), 1.0 - exp(-1.8 * delta)))
	else:
		torch.takeover_dir = Vector2.ZERO
	# The floor has your feet.
	p.grip = lerpf(1.0, GRIP_MIN, tk)
	# The walls close in: the view tightens and the edges bulge inwards.
	p.zoom_mods["takeover"] = 1.0 + 0.2 * tk
	mat.set_shader_parameter("close", tk * (0.85 + 0.15 * beat()))
	# W, fighting it.
	for step in [[0.2, "takeover_torch"], [0.5, "takeover_not_me"], [0.8, "takeover_cant"]]:
		if tk >= float(step[0]) and not _said.has(step[1]):
			_said[step[1]] = true
			Narrator.say(step[1])
	takeover_debug = "lag %.2f s  takeover %.0f%%  grip %.0f%%" % [lag, tk * 100.0, p.grip * 100.0]


func _clear_takeover(p) -> void:
	if p.torch != null:
		p.torch.takeover_lag = 0.0
		p.torch.takeover = 0.0
		p.torch.takeover_dir = Vector2.ZERO
	p.grip = 1.0
	p.zoom_mods.erase("takeover")
	takeover = 0.0
	takeover_debug = ""


func _on_respawn_soon() -> void:
	# (Death: the folds and the push reset with the room.)
	for f: Dictionary in _folds:
		f.clear = f.full
	_in_pool_steps = 0


## F3: one line.
func debug_line() -> String:
	var p = GameState.player
	if p == null or not inside:
		return ""
	var folds := PackedStringArray()
	for f: Dictionary in _folds:
		folds.append("%d%s" % [int(f.clear), "*" if f.lit else ""])
	return "ZONE 4: %s  breath %.2f  beat %d  recoil %.2f  takeover %.2f  folds (clearance px, * lit) %s  waves %d  push %.0f  strands snapped %d/%d  prints %d  drags %d" % [
			zone4.room_at(p.global_position), breath(), beats, recoil, takeover, ", ".join(folds), _waves.size(), p.ext_push,
			_strands.filter(func(s): return s.snapped).size(), _strands.size(), _prints.size(), _drags.size()] \
			+ "  ART: beam %dpx %d deg, edge occluders %d, canvas %s" % [int(p.torch.cone_length), int(p.torch.cone_angle_deg),
					zone4.occluders.size(), _canvas_debug()] \
			+ ("  TORCH: " + takeover_debug if takeover_debug != "" else "")


## F3: the room's canvas slice (where it sits, how big) and its room height.
func _canvas_debug() -> String:
	var id: String = zone4.room_at(GameState.player.global_position)
	if id == "" or not zone4.rooms[id].has("mural"):
		return "-"
	var m: Sprite2D = zone4.rooms[id].mural
	return "%s %dx%d at %d,%d, room %dpx tall" % [id, m.texture.get_width(), m.texture.get_height(),
			int(m.position.x), int(m.position.y), int(zone4.room_rect(id).size.y)]

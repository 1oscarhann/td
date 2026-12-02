extends Node2D
## One body of the flooded section's water, drawn.
##  - Black. Nothing below the surface is ever visible: it's drawn over
##    everything that wades in it (z 6), so your legs vanish at the waterline.
##  - The surface wobbles a little.
##  - Where the torch hits it, it shimmers: the surface line and a scatter of
##    glints are lit by the torch (lit material: dark everywhere else).
##  - It steams faintly in the beam (it's warm): steam particles drawn lit, so
##    you only see them where the torch is.
##  - Wakes round anything wading, growing with its speed; the creature's
##    rings (flood.rings). These are drawn unshaded: visible even in the dark.
## Cheap: rings and wakes are drawn lines, not a fluid sim.

var flood = null
var body_id := ""
var _t := 0.0
var _glow: Node2D                       # unshaded overlay: rings and wakes
var _steam: CPUParticles2D


func _ready() -> void:
	z_as_relative = false
	z_index = 6                        # over the player (5) and the creatures
	# Rings and wakes go on their own canvas layer, above the zone's darkness
	# (CanvasModulate dims everything on the world layer, lit or not) but under
	# the post effects and the UI, following the camera.
	_glow = Node2D.new()
	_glow.draw.connect(_draw_glow)
	flood.glow_layer().add_child(_glow)
	_steam = CPUParticles2D.new()
	_steam.z_as_relative = false
	_steam.z_index = 7
	_steam.amount = 36
	_steam.lifetime = 3.5
	_steam.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_steam.direction = Vector2(0, -1)
	_steam.spread = 25.0
	_steam.gravity = Vector2(0, -4)
	_steam.initial_velocity_min = 3.0
	_steam.initial_velocity_max = 7.0
	_steam.scale_amount_min = 2.0
	_steam.scale_amount_max = 4.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.85, 0.88, 0.9, 0.0))
	ramp.add_point(0.3, Color(0.85, 0.88, 0.9, 0.22))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.85, 0.88, 0.9, 0.0))
	_steam.color_ramp = ramp
	add_child(_steam)


func _exit_tree() -> void:
	if is_instance_valid(_glow):
		_glow.queue_free()


func _process(delta: float) -> void:
	_t += delta
	if flood == null or not flood.bodies.has(body_id):
		return
	var b: Dictionary = flood.bodies[body_id]
	var w := float(b.x1) - float(b.x0)
	_steam.position = Vector2((float(b.x0) + float(b.x1)) * 0.5, float(b.surface) - 2.0)
	_steam.emission_rect_extents = Vector2(w * 0.5, 1.0)
	_steam.amount = clampi(int(w / 20.0), 8, 64)
	queue_redraw()
	_glow.queue_redraw()


func wobble(x: float) -> float:
	return sin(x * 0.045 + _t * 1.1) * 0.6 + sin(x * 0.11 - _t * 1.7) * 0.4


func _draw() -> void:
	if flood == null or not flood.bodies.has(body_id):
		return
	var b: Dictionary = flood.bodies[body_id]
	var s := float(b.surface)
	var x0 := float(b.x0)
	var x1 := float(b.x1)
	var bottom := float(b.bottom)
	# The black, with a gently moving top edge.
	var pts := PackedVector2Array()
	var x := x0
	while x < x1:
		pts.append(Vector2(x, s + wobble(x)))
		x += 4.0
	pts.append(Vector2(x1, s + wobble(x1)))
	var line := pts.duplicate()
	pts.append(Vector2(x1, bottom))
	pts.append(Vector2(x0, bottom))
	draw_colored_polygon(pts, Color(0.012, 0.014, 0.018, 1.0))
	# The surface line: grey, so the torch can light it (the shimmer).
	draw_polyline(line, Color(0.24, 0.26, 0.29, 1.0), 1.0)
	# Glints on the surface that only the torch brings out.
	var k := 0
	x = x0 + 3.0
	while x < x1:
		var g := sin(x * 0.37 + _t * 2.3 + k) * sin(x * 0.13 - _t * 1.4)
		if g > 0.55:
			draw_rect(Rect2(x, s + wobble(x) - 1.0, 3.0, 1.0), Color(0.9, 0.92, 0.95, (g - 0.55) * 2.0))
		x += 5.0
		k += 1


## Unshaded: the rings and the wakes, faint but visible even without light.
func _draw_glow() -> void:
	if flood == null or not flood.bodies.has(body_id):
		return
	var b: Dictionary = flood.bodies[body_id]
	var s := float(b.surface)
	var x0 := float(b.x0)
	var x1 := float(b.x1)
	# Rings: an expanding pale crest on the surface (seen edge-on, either side
	# of where it started). Fairness pass: always readable on black water, and
	# bigger: a bright crest, a dark trough behind it, a faint line ahead.
	for r in flood.rings:
		if r.body != body_id:
			continue
		var rad := float(r.radius)
		var a := float(r.alpha)
		if a <= 0.0:
			continue
		var col := Color(0.95, 0.98, 1.0, a)
		for side in [-1.0, 1.0]:
			var cx: float = float(r.x) + side * rad
			if cx < x0 or cx > x1:
				continue
			var back: float = -side
			# A soft halo first, so it reads on the black even at a glance.
			_glow.draw_line(Vector2(cx - 14.0, s - 2.0), Vector2(cx + 14.0, s - 2.0), Color(0.75, 0.85, 0.95, a * 0.22), 6.0)
			_glow.draw_line(Vector2(cx - 12.0, s), Vector2(cx - 5.0, s - 4.0), col, 1.0)
			_glow.draw_line(Vector2(cx - 5.0, s - 4.0), Vector2(cx + 5.0, s - 4.0), col, 2.0)
			_glow.draw_line(Vector2(cx + 5.0, s - 4.0), Vector2(cx + 12.0, s), col, 1.0)
			_glow.draw_line(Vector2(cx - 20.0, s), Vector2(cx + 20.0, s), Color(col.r, col.g, col.b, a * 0.6), 1.0)
			# The wake it leaves: a second, fainter crest just behind.
			_glow.draw_line(Vector2(cx + back * 14.0 - 4.0, s - 1.0), Vector2(cx + back * 14.0 + 4.0, s - 1.0), Color(col.r, col.g, col.b, a * 0.45), 1.0)
		if rad < 14.0:
			_glow.draw_line(Vector2(float(r.x) - rad, s - 1.0), Vector2(float(r.x) + rad, s - 1.0), Color(0.8, 0.86, 0.9, a * 0.6), 1.0)
	# Bulges, wakes, bubbles, and its back breaking the surface.
	for wv in flood.surface_marks:
		if wv.body != body_id:
			continue
		var wx := float(wv.x)
		var wa := float(wv.alpha)
		var wl := float(wv.size)
		if wv.get("bubble", false):
			_glow.draw_rect(Rect2(Vector2(wx, s - 1.0 - float(wv.height) * 0.4 * (1.0 - clampf(float(wv.life), 0.0, 1.0))).round(), Vector2(1, 1)), Color(0.8, 0.86, 0.9, maxf(wa, 0.5)))
			continue
		if wv.get("hump", false):
			_draw_hump(wv, s)
			continue
		_glow.draw_line(Vector2(wx - wl, s), Vector2(wx, s - float(wv.height)), Color(0.7, 0.76, 0.8, wa * 0.8), 1.0)
		_glow.draw_line(Vector2(wx, s - float(wv.height)), Vector2(wx + wl, s), Color(0.7, 0.76, 0.8, wa * 0.8), 1.0)
	# Things swimming (the rat): a small dark head and a pale V wake.
	for c in flood.critters:
		if c.body != body_id or c.under:
			continue
		var rx := float(c.x)
		var d := float(c.dir)
		# (Wet fur catches what light there is: a grey back, two eye glints.)
		_glow.draw_rect(Rect2(Vector2(rx - 3.0, s - 2.0).round(), Vector2(6, 2)), Color(0.36, 0.33, 0.31, 0.95))
		_glow.draw_rect(Rect2(Vector2(rx + d * 3.0 - 1.0, s - 3.0).round(), Vector2(3, 2)), Color(0.42, 0.38, 0.35, 0.95))
		_glow.draw_rect(Rect2(Vector2(rx + d * 4.0, s - 3.0).round(), Vector2(1, 1)), Color(0.95, 0.9, 0.8, 0.95))
		_glow.draw_line(Vector2(rx - 3.0, s), Vector2(rx + 3.0, s), Color(0.85, 0.9, 0.95, 0.7), 1.0)
		var ph := fmod(_t * 2.0, 1.0)
		for k in 4:
			var back2 := 5.0 + (k + ph) * 5.0
			var wa2 := 0.9 * (1.0 - (k + ph) / 4.0)
			_glow.draw_rect(Rect2(Vector2(rx - d * back2, s - 1.0 - (k + ph) * 0.6).round(), Vector2(1, 1)), Color(0.75, 0.8, 0.84, wa2))
			_glow.draw_rect(Rect2(Vector2(rx - d * back2, s + (k + ph) * 0.6).round(), Vector2(1, 1)), Color(0.75, 0.8, 0.84, wa2))
	# Your wake: a ripple either side of your legs, bigger the faster you go.
	var p = GameState.player
	if p != null and p.depth_class >= 1:
		var px: float = p.global_position.x
		if px >= x0 and px <= x1:
			var sp := absf(p.velocity.x)
			if sp > 2.0:
				var reach := 6.0 + sp * 0.18
				var a2 := clampf(sp / 60.0, 0.15, 0.7)
				var wc := Color(0.62, 0.68, 0.72, a2 * 0.7)
				var back := -signf(p.velocity.x)
				var ph := fmod(_t * 3.0, 1.0)
				_glow.draw_line(Vector2(px - 5.0, s - 1.0), Vector2(px + 5.0, s - 1.0), wc, 1.0)
				_glow.draw_line(Vector2(px + back * (6.0 + reach * ph), s - 1.0), Vector2(px + back * (10.0 + reach * ph), s - 1.0), Color(wc.r, wc.g, wc.b, a2 * (1.0 - ph)), 1.0)
				_glow.draw_line(Vector2(px - back * 7.0, s - 2.0), Vector2(px - back * (7.0 + reach * 0.3), s - 1.0), wc, 1.0)


## Its back breaking the surface (first detection): a dark mound with a wet
## sheen along the top, rising then sinking, its ridge swinging round to face
## you over the first half second.
func _draw_hump(wv: Dictionary, s: float) -> void:
	var life := float(wv.life)
	var age := 1.8 - life
	var up := clampf(age / 0.25, 0.0, 1.0) * clampf(life / 0.6, 0.0, 1.0)
	var h := float(wv.height) * up
	if h < 0.5:
		return
	var w := float(wv.size)
	var cx := float(wv.x)
	var turn := clampf(age / 0.5, 0.0, 1.0)
	var face := float(wv.get("face", 1.0))
	# The ridge leans away at first, then towards you.
	var lean := lerpf(-0.5, 0.6, turn) * face
	var pts := PackedVector2Array()
	for i in 13:
		var u := float(i) / 12.0
		var xx := lerpf(-w, w, u)
		var k := 1.0 - pow(absf(u * 2.0 - 1.0), 1.6)
		pts.append(Vector2(cx + xx + lean * k * w * 0.35, s - h * k))
	pts.append(Vector2(cx + w, s + 1.0))
	pts.append(Vector2(cx - w, s + 1.0))
	_glow.draw_colored_polygon(pts, Color(0.03, 0.03, 0.035, 0.95))
	for i in range(1, 12):
		_glow.draw_line(pts[i - 1], pts[i], Color(0.55, 0.6, 0.64, 0.75 * up), 1.0)
	# The water sheeting off it.
	for k2 in 4:
		var dx := lerpf(-w, w, (k2 + 0.5) / 4.0)
		_glow.draw_line(Vector2(cx + dx, s - h * 0.4), Vector2(cx + dx, s), Color(0.7, 0.76, 0.8, 0.4 * up), 1.0)

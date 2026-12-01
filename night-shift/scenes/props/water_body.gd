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
	# Rings: an expanding pale ellipse on the surface (seen edge-on: a flat
	# arc either side of where it started).
	for r in flood.rings:
		if r.body != body_id:
			continue
		var rad := float(r.radius)
		var a := float(r.alpha)
		if a <= 0.0:
			continue
		var col := Color(0.82, 0.88, 0.92, a)
		for side in [-1.0, 1.0]:
			var cx: float = float(r.x) + side * rad
			if cx < x0 or cx > x1:
				continue
			# A ring seen edge-on: a little crest travelling outwards.
			_glow.draw_line(Vector2(cx - 7.0, s), Vector2(cx - 3.0, s - 2.0), col, 1.0)
			_glow.draw_line(Vector2(cx - 3.0, s - 2.0), Vector2(cx + 3.0, s - 2.0), col, 2.0)
			_glow.draw_line(Vector2(cx + 3.0, s - 2.0), Vector2(cx + 7.0, s), col, 1.0)
			_glow.draw_line(Vector2(cx - 12.0, s), Vector2(cx + 12.0, s), Color(col.r, col.g, col.b, a * 0.35), 1.0)
		if rad < 14.0:
			_glow.draw_line(Vector2(float(r.x) - rad, s - 1.0), Vector2(float(r.x) + rad, s - 1.0), Color(0.8, 0.86, 0.9, a * 0.6), 1.0)
	# Bulges and wakes the creature makes moving fast (phase 3).
	for wv in flood.surface_marks:
		if wv.body != body_id:
			continue
		var wx := float(wv.x)
		var wa := float(wv.alpha)
		var wl := float(wv.size)
		_glow.draw_line(Vector2(wx - wl, s), Vector2(wx, s - float(wv.height)), Color(0.7, 0.76, 0.8, wa * 0.8), 1.0)
		_glow.draw_line(Vector2(wx, s - float(wv.height)), Vector2(wx + wl, s), Color(0.7, 0.76, 0.8, wa * 0.8), 1.0)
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

class_name FloodProp
extends Node2D
## Things in the flooded section's water. Never explained.
##   fallen_shelf: a toppled shelving unit, its top end poking out
##   box_stack:    stock boxes stacked on a shelf, dry on top
##   float_box:    a stock box floating, bobbing (rings bump it: see the creature)
##   crisp_packet: drifts slowly across the surface
##   hivis:        a hi-vis vest snagged on a pipe, dripping
##   sunk_torch:   a torch lying on the bottom. You only see its glow through
##                 the black, faint, dimming slowly over minutes
## The water body draws over anything below its surface (z 6); floating things
## sit at z 3 so only what's above the waterline shows.
## Root: on the floor under it (or `above_floor` up), x = its middle.

@export var kind := "float_box"
@export var prop_id := ""

var _t := 0.0
var _home := Vector2.ZERO
var _drift := 0.0                 # crisp packet: how far it's drifted
var _bump := 0.0                  # a ring hit it: a jolt
var _glow := 1.0                  # sunk torch: dims slowly
var _light: PointLight2D = null


func _ready() -> void:
	z_as_relative = false
	z_index = 3 if kind != "sunk_torch" else 7
	_home = position
	_t = randf() * 10.0
	add_to_group("flood_props")
	if kind == "sunk_torch":
		# A dim glow on the walls nearby, like light coming up through murk.
		_light = PointLight2D.new()
		_light.texture = load("res://art/fx/soft_light.tres") if ResourceLoader.exists("res://art/fx/soft_light.tres") else null
		if _light.texture == null:
			var g := GradientTexture2D.new()
			g.fill = GradientTexture2D.FILL_RADIAL
			g.fill_from = Vector2(0.5, 0.5)
			g.fill_to = Vector2(1.0, 0.5)
			var gr := Gradient.new()
			gr.set_color(0, Color(1, 1, 1, 1))
			gr.set_color(1, Color(1, 1, 1, 0))
			g.gradient = gr
			g.width = 128
			g.height = 128
			_light.texture = g
		_light.color = Color(1.0, 0.86, 0.55)
		_light.energy = 0.35
		_light.texture_scale = 1.2
		_light.position = Vector2(0, -26)
		add_child(_light)


## A ring went through it: it jolts (the creature's teaching ping, phase 4).
func bump() -> void:
	_bump = 1.0


## After a death in the water nothing is quite where it was: move it.
func shift(dx: float) -> void:
	_home.x += dx
	position.x = _home.x


func _surface() -> float:
	var fl = GameState.flood
	return fl.surface_at(global_position.x) if fl != null else global_position.y - 22.0


func _process(delta: float) -> void:
	_t += delta
	_bump = move_toward(_bump, 0.0, delta * 1.6)
	match kind:
		"float_box", "crisp_packet":
			var s := _surface()
			if s < INF:
				var bob := sin(_t * 1.3) * 1.2 + _bump * sin(_t * 30.0) * 2.0
				if kind == "crisp_packet":
					_drift += delta * 3.0
					position.x = _home.x + sin(_drift * 0.11) * 70.0
				else:
					position.x = _home.x + sin(_t * 0.23) * 3.0 + _bump * 3.0
				global_position.y = s + bob
		"sunk_torch":
			_glow = maxf(0.08, _glow - delta / 600.0)    # ten minutes to almost nothing
			if _light != null:
				_light.energy = 0.35 * _glow * (0.92 + 0.08 * sin(_t * 0.7))
	queue_redraw()


func _draw() -> void:
	match kind:
		"fallen_shelf":
			# Toppled: a steel frame leaning out of the water at an angle.
			var a := Vector2(-20, 0)
			var b := Vector2(18, -56)
			var steel := Color(0.36, 0.37, 0.4)
			draw_line(a, b, steel, 3.0)
			draw_line(a + Vector2(14, 4), b + Vector2(14, 4), steel, 3.0)
			for k in 5:
				var t := 0.2 + k * 0.18
				draw_line(a.lerp(b, t), (a + Vector2(14, 4)).lerp(b + Vector2(14, 4), t), Color(0.3, 0.31, 0.33), 2.0)
			draw_rect(Rect2(b.x - 4, b.y - 6, 12, 7), Color(0.42, 0.32, 0.2))     # a box still wedged on top
		"box_stack":
			draw_rect(Rect2(-12, -14, 24, 14), Color(0.45, 0.35, 0.22))
			draw_rect(Rect2(-9, -26, 18, 12), Color(0.5, 0.39, 0.24))
			draw_line(Vector2(-9, -20), Vector2(9, -20), Color(0.3, 0.22, 0.13), 1.0)
			draw_rect(Rect2(-12, -15, 24, 2), Color(0.18, 0.13, 0.08))           # the wet line
		"float_box":
			var tilt := sin(_t * 0.9) * 0.12 + _bump * 0.3
			draw_set_transform(Vector2.ZERO, tilt, Vector2.ONE)
			draw_rect(Rect2(-9, -7, 18, 14), Color(0.46, 0.36, 0.22))
			draw_line(Vector2(-9, -2), Vector2(9, -2), Color(0.32, 0.24, 0.14), 1.0)
			draw_rect(Rect2(-3, -7, 6, 3), Color(0.85, 0.82, 0.72, 0.8))          # the label
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"crisp_packet":
			var tilt := sin(_t * 1.7) * 0.25
			draw_set_transform(Vector2.ZERO, tilt, Vector2.ONE)
			draw_rect(Rect2(-5, -2, 10, 3), Color(0.82, 0.16, 0.12))
			draw_rect(Rect2(-3, -2, 4, 1), Color(0.95, 0.85, 0.3))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		"hivis":
			# A vest hanging off a pipe: yellow, two grey reflective stripes, wet.
			var sway := sin(_t * 0.8) * 1.0
			var pts := PackedVector2Array([Vector2(-6, 0), Vector2(6, 0), Vector2(8 + sway, 18), Vector2(-7 + sway, 20)])
			draw_colored_polygon(pts, Color(0.78, 0.74, 0.12))
			draw_line(Vector2(-6 + sway * 0.4, 8), Vector2(7 + sway * 0.4, 8), Color(0.7, 0.72, 0.74), 2.0)
			draw_line(Vector2(-7 + sway * 0.8, 14), Vector2(8 + sway * 0.8, 14), Color(0.7, 0.72, 0.74), 2.0)
			if int(_t * 2.0) % 3 == 0:
				draw_rect(Rect2(sway, 20 + fmod(_t * 40.0, 10.0), 1, 2), Color(0.5, 0.55, 0.6, 0.6))   # a drip
		"sunk_torch":
			# Only its glow, through the black: a faint smudge at the surface.
			var s := _surface()
			var y := (s - global_position.y) if s < INF else -20.0
			var a := 0.16 * _glow * (0.9 + 0.1 * sin(_t * 0.7))
			for k in 4:
				var w := 22.0 - k * 5.0
				draw_rect(Rect2(-w, y + 1 + k, w * 2.0, 2), Color(0.9, 0.78, 0.45, a * (0.4 + k * 0.2)))

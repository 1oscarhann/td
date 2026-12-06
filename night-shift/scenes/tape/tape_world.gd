class_name TapeWorld
extends Node3D
## THE TAPE: the footage itself. A small low-poly 3D world (PS1 / Backrooms:
## boxes, the game's own 16 px textures nearest-filtered, depth fog that eats
## everything past ~8 m, one weak light on the camera) that rebuilds your own
## route through zones 1 and 2 as first-person corridors, in the same order.
## The side-scroller's left-to-right becomes walking forward (-Z here); the
## back wall becomes the left wall, so the back-wall doors are on the left.
##
## Four clips, cut together like a tape (a tear and roll at each cut):
##   0.0- 5.2  the stairs down + B1 (the chair, the sealed door)
##   5.2-11.4  B3: the crouch under the low ceiling, FUSE BOX >, the boarded panel
##  11.4-17.0  Z2-1: the pipe, the cone, the ladder up into the hatch
##  17.0-41.2  one take: Z2-3 (radio, crouch, pallet, beam, the tight door),
##             Z2-4 (the tarp, the stopped clock, the door that creaked) and,
##             from 32 s, the room you're in right now. He's at the shelf.
##
## What's on it that you never saw (still, never attacking, built up from
## easy-to-miss to can't-miss):
##   ceiling  the Thing folded into a gap in B3's low ceiling, looking down
##   hide     a figure standing in the hiding spot you used
##   arms     two arms hanging over Z2-3's tight doorway
##   end      the Thing standing dead still at the far end of Z2-4, by the
##            door that creaked, at the edge of the fog
## and then him: the worker, back to the camera, at the shelf.
##
## Everything is built in code at start (no scene file), loads its textures
## with load() (nothing is preloaded by the game), and goes when the tape's
## view frees it.

const TILE := 0.6
const PX := TILE / 16.0                 # one game pixel, in metres
const EYE := 1.58
const DUCK := 0.98
const LENGTH := 41.2
const BLUE_AT := 40.0
const BREATH_STOP := 39.0
const ROOM_AT := 32.0
const STEP_M := 0.62
const CLIP_GAP := 80.0                  # the clips sit this far apart on X
const TABLE_HZ := 60.0
const LIGHT_E := 2.5
const FILL_E := 0.32

## The colours sampled from art/player/player.png (the worker).
const C_HAIR := Color8(42, 33, 29)
const C_POLO := Color8(48, 64, 72)
const C_POLO_DARK := Color8(34, 46, 54)
const C_STRIPE := Color8(200, 180, 60)
const C_SKIN := Color8(134, 102, 82)
const C_SKIN_DARK := Color8(98, 72, 58)
const C_TROUSERS := Color8(30, 33, 38)
const C_BOOTS := Color8(20, 22, 26)

## (The consts again, as members: the view reaches them through an untyped ref.)
var length := LENGTH
var breath_stop := BREATH_STOP
var blue_at := BLUE_AT

var ctx: Dictionary = {}
var cam: Camera3D
var light: SpotLight3D
var fill: OmniLight3D
var worker: Node3D
var worker_head: Node3D
## [{id, t0, t1, root, keys: [[t, Vector3, yaw, pitch], ...]}]
var clips: Array = []
## What the camera sees that you didn't: [{id, node, t, what}]
var hidden: Array = []
var spot_sec := ""                      # where the hide figure is
var crouched := false
var facing := 1

var _ps1: Shader
var _white: ImageTexture
var _tiles: Image
var _atlas := {}
var _flats := {}
var _rng := RandomNumberGenerator.new()
var _dist := PackedFloat32Array()       # path length (per clip) at each 1/60 s
var _focus_hunts: Array = []            # [[t0, dur, amount]]
var _glitches: Array = []               # [[t, half_width, amount]]


func build(context: Dictionary) -> void:
	ctx = context
	_rng.seed = 7341
	crouched = bool(ctx.get("crouched", false))
	facing = int(ctx.get("facing", 1))
	spot_sec = str(ctx.get("spot_sec", ""))
	if not spot_sec in ["B1", "Z2-1", "Z2-3", "Z2-4"]:
		spot_sec = "Z2-4"                # the hiding lesson's tarp: everyone's used it
	_ps1 = load("res://scenes/tape/ps1.gdshader")
	var w := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	w.fill(Color.WHITE)
	_white = ImageTexture.create_from_image(w)
	_tiles = (load("res://art/tiles/tiles.png") as Texture2D).get_image()
	if _tiles.is_compressed():
		_tiles.decompress()
	_tiles.convert(Image.FORMAT_RGBA8)
	_build_camera()
	_clip_stairs()
	_clip_b3()
	_clip_z21()
	_clip_long()
	_build_tables()


# ================================================================== the camera

func _build_camera() -> void:
	cam = Camera3D.new()
	cam.fov = 54.0
	cam.near = 0.04
	cam.far = 40.0
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.0, 0.0, 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.29, 0.26)
	env.ambient_light_energy = 0.09
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.052, 0.047, 0.042)
	env.fog_light_energy = 1.0
	env.fog_density = 1.0
	env.fog_depth_begin = 1.4
	env.fog_depth_end = 8.6
	env.fog_depth_curve = 1.25
	env.fog_sky_affect = 0.0
	cam.environment = env
	add_child(cam)
	# The camera's own light: weak, warm, a narrow-ish cone. The only light.
	light = SpotLight3D.new()
	light.spot_range = 11.0
	light.spot_angle = 31.0
	light.spot_angle_attenuation = 1.4
	light.spot_attenuation = 0.55
	light.light_energy = LIGHT_E
	light.light_color = Color(1.0, 0.87, 0.68)
	light.light_specular = 0.0
	light.shadow_enabled = false
	light.position = Vector3(0.06, -0.05, 0.0)
	cam.add_child(light)
	# A little spill round the cone, so close walls don't fall to pure black.
	fill = OmniLight3D.new()
	fill.omni_range = 2.6
	fill.omni_attenuation = 1.6
	fill.light_energy = FILL_E
	fill.light_color = Color(1.0, 0.9, 0.75)
	fill.light_specular = 0.0
	cam.add_child(fill)


# ============================================================== the materials

## A wall/floor/ceiling material from the tile atlas (tiles.png column `col`):
## a 4x4 patch of its three variants, laid on in world space (0.6 m a tile).
func _wmat(col: int, tint := Color.WHITE) -> ShaderMaterial:
	var key := "%d/%s" % [col, tint.to_html()]
	if _atlas.has(key):
		return _atlas[key]
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for i in 4:
		for j in 4:
			var row := _rng.randi_range(0, 2)
			img.blit_rect(_tiles, Rect2i(col * 16, row * 16, 16, 16), Vector2i(i * 16, j * 16))
	var m := ShaderMaterial.new()
	m.shader = _ps1
	m.set_shader_parameter("albedo_tex", ImageTexture.create_from_image(img))
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("tile_m", TILE * 4.0)
	m.set_shader_parameter("world_uv", true)
	_atlas[key] = m
	return m


## A plain colour (the worker, small props).
func _flat(c: Color) -> ShaderMaterial:
	var key := c.to_html()
	if _flats.has(key):
		return _flats[key]
	var m := ShaderMaterial.new()
	m.shader = _ps1
	m.set_shader_parameter("albedo_tex", _white)
	m.set_shader_parameter("tint", c)
	m.set_shader_parameter("world_uv", false)
	_flats[key] = m
	return m


## A prop texture on a quad (its own UVs, cut out where it's transparent).
func _tmat(path: String, tint := Color.WHITE) -> ShaderMaterial:
	var key := path + tint.to_html()
	if _flats.has(key):
		return _flats[key]
	var m := ShaderMaterial.new()
	m.shader = _ps1
	m.set_shader_parameter("albedo_tex", load(path))
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("world_uv", false)
	m.set_shader_parameter("alpha_cut", 0.5)
	_flats[key] = m
	return m


# ================================================================ the builders

func _box(r: Node3D, center: Vector3, size: Vector3, mat: Material, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = center
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.add_child(mi)
	return mi


## A box from two corners.
func _span(r: Node3D, a: Vector3, b: Vector3, mat: Material) -> MeshInstance3D:
	var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z))
	var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z))
	return _box(r, (lo + hi) * 0.5, hi - lo, mat)


## A flat textured quad: `size` in metres, facing +Z then turned by yaw.
func _quad(r: Node3D, center: Vector3, size: Vector2, mat: Material, yaw_deg := 0.0, pitch_deg := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size
	mi.mesh = qm
	mi.material_override = mat
	mi.position = center
	mi.rotation_degrees = Vector3(pitch_deg, yaw_deg, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.add_child(mi)
	return mi


## A prop texture stood on a wall: its own size (px -> m), bottom at `base`.
## side: "left" (on the left wall, facing +X), "right" (facing -X), "end" (+Z).
func _decal(r: Node3D, path: String, base: Vector3, side: String, tint := Color.WHITE, scale := 1.0) -> MeshInstance3D:
	var tex: Texture2D = load(path)
	var sz := Vector2(tex.get_width(), tex.get_height()) * PX * scale
	var yaw := 90.0 if side == "left" else (-90.0 if side == "right" else 0.0)
	return _quad(r, base + Vector3(0, sz.y * 0.5, 0), sz, _tmat(path, tint), yaw)


func _cyl(r: Node3D, center: Vector3, radius_top: float, radius_bottom: float, h: float, mat: Material, rot_deg := Vector3.ZERO, segs := 8) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius_top
	cm.bottom_radius = radius_bottom
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.position = center
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.add_child(mi)
	return mi


## A wall along Z at x (thickness 0.2, outside the room), with door gaps:
## gaps = [[z_a, z_b, top]] (an opening from the floor to `top`).
func _wall_x(r: Node3D, x: float, out_dir: float, z0: float, z1: float, y0: float, y1: float, mat: Material, gaps := []) -> void:
	var xc := x + out_dir * 0.1
	var cuts := []
	for g in gaps:
		cuts.append([maxf(g[0], g[1]), minf(g[0], g[1]), float(g[2])])
	cuts.sort_custom(func(a, b): return a[0] > b[0])
	var za := maxf(z0, z1)
	var zb := minf(z0, z1)
	var cur := za
	for c in cuts:
		if c[0] < cur - 0.001:
			_span(r, Vector3(xc - 0.1, y0, c[0]), Vector3(xc + 0.1, y1, cur), mat)
		if c[2] < y1:
			_span(r, Vector3(xc - 0.1, c[2], c[1]), Vector3(xc + 0.1, y1, c[0]), mat)
		cur = c[1]
	if cur > zb + 0.001:
		_span(r, Vector3(xc - 0.1, y0, zb), Vector3(xc + 0.1, y1, cur), mat)


## A wall across X at z (thickness 0.2 past z in out_dir), with gaps [[x_a, x_b, top]].
func _wall_z(r: Node3D, z: float, out_dir: float, x0: float, x1: float, y0: float, y1: float, mat: Material, gaps := []) -> void:
	var zc := z + out_dir * 0.1
	var cuts := []
	for g in gaps:
		cuts.append([minf(g[0], g[1]), maxf(g[0], g[1]), float(g[2])])
	cuts.sort_custom(func(a, b): return a[0] < b[0])
	var cur := minf(x0, x1)
	var xe := maxf(x0, x1)
	for c in cuts:
		if c[0] > cur + 0.001:
			_span(r, Vector3(cur, y0, zc - 0.1), Vector3(c[0], y1, zc + 0.1), mat)
		if c[2] < y1:
			_span(r, Vector3(c[0], c[2], zc - 0.1), Vector3(c[1], y1, zc + 0.1), mat)
		cur = c[1]
	if cur < xe - 0.001:
		_span(r, Vector3(cur, y0, zc - 0.1), Vector3(xe, y1, zc + 0.1), mat)


## Floor (top at y=0) and ceiling (bottom at h) over a rectangle.
func _floor_ceil(r: Node3D, x0: float, x1: float, z0: float, z1: float, h: float, floor_mat: Material, ceil_mat: Material, y := 0.0) -> void:
	_span(r, Vector3(x0 - 0.2, y - 0.2, z0), Vector3(x1 + 0.2, y, z1), floor_mat)
	if ceil_mat != null:
		_span(r, Vector3(x0 - 0.2, h, z0), Vector3(x1 + 0.2, h + 0.2, z1), ceil_mat)


## A door in a wall's gap: the door texture, a dark frame, optionally ajar
## (swung `open_deg` about its hinge at hinge_z, into -X).
func _door_left(r: Node3D, x: float, z_mid: float, tint: Color, open_deg := 0.0) -> Node3D:
	var frame := _flat(Color(0.09, 0.09, 0.1))
	_span(r, Vector3(x - 0.02, 0, z_mid + 0.47), Vector3(x + 0.06, 2.04, z_mid + 0.43), frame)
	_span(r, Vector3(x - 0.02, 0, z_mid - 0.47), Vector3(x + 0.06, 2.04, z_mid - 0.43), frame)
	_span(r, Vector3(x - 0.02, 1.96, z_mid - 0.47), Vector3(x + 0.06, 2.04, z_mid + 0.47), frame)
	var hinge := Node3D.new()
	hinge.position = Vector3(x + 0.015, 0, z_mid + 0.43)
	r.add_child(hinge)
	var h := 1.96
	var w := 0.86
	_quad(hinge, Vector3(0, h * 0.5, -w * 0.5), Vector2(w, h), _tmat("res://art/props/door.png", tint), 90.0)
	# The back of the door (so it's not see-through from the other side).
	_quad(hinge, Vector3(-0.01, h * 0.5, -w * 0.5), Vector2(w, h), _flat(tint.darkened(0.55)), -90.0)
	hinge.rotation_degrees.y = open_deg         # swings into -X (the room behind)
	return hinge


## A creature (or the figure) as a flat Doom-style billboard: `path`, feet at
## `feet`, `foot_row` = the pixel row of its feet, `px` metres per pixel.
func _billboard(r: Node3D, path: String, feet: Vector3, foot_row: float, px := PX, shaded := true, flip := false, modulate := Color.WHITE) -> Sprite3D:
	var tex: Texture2D = load(path)
	var s := Sprite3D.new()
	s.texture = tex
	s.pixel_size = px
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.shaded = shaded
	s.double_sided = true
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.flip_v = flip
	s.modulate = modulate
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var up := (foot_row - tex.get_height() * 0.5) * px
	s.position = feet + Vector3(0, -up if flip else up, 0)
	r.add_child(s)
	return s


func _sign(r: Node3D, center: Vector3, text: String, yaw_deg: float) -> void:
	var holder := Node3D.new()
	holder.position = center
	holder.rotation_degrees.y = yaw_deg
	r.add_child(holder)
	_box(holder, Vector3(0, 0, -0.015), Vector3(0.78, 0.2, 0.03), _flat(Color(0.62, 0.58, 0.44)))
	var l := Label3D.new()
	l.text = text
	l.font = load("res://fonts/VT323-Regular.ttf")
	l.font_size = 25
	l.pixel_size = 0.0055
	l.modulate = Color(0.12, 0.08, 0.06)
	l.outline_size = 0
	l.shaded = true
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	l.position = Vector3(0, 0, 0.004)
	holder.add_child(l)


func _clip_root(i: int) -> Node3D:
	var r := Node3D.new()
	r.name = "Clip%d" % i
	r.position = Vector3(i * CLIP_GAP, 0, 0)
	add_child(r)
	return r


## Register a hidden thing: `from` = the clip-local box the camera must be in
## to have a line to it (the rooms: the walls block the rest).
func _hidden(id: String, n: Node3D, t: float, what: String, from_lo: Vector3, from_hi: Vector3) -> void:
	hidden.append({"id": id, "node": n, "t": t, "what": what, "from": AABB(from_lo, from_hi - from_lo)})


func _hide_figure(r: Node3D, feet: Vector3, t: float, what: String, bright := 0.5, from_lo := Vector3(-99, -9, -99), from_hi := Vector3(99, 9, 99)) -> void:
	var f := _billboard(r, "res://art/tape/figure.png", feet, 47.0, PX * 0.98, true, false, Color(bright, bright * 1.06, bright * 1.06))
	f.name = "HideFigure"
	_hidden("hide", f, t, what, from_lo, from_hi)


# ============================================================ clip 0: the stairs

func _clip_stairs() -> void:
	var r := _clip_root(0)
	var wall := _wmat(2)
	var flo := _wmat(5)
	var ceil_m := _wmat(7)
	var x0 := -1.6
	var x1 := 1.4
	# The room and the stairwell over its right half.
	_span(r, Vector3(x0 - 0.2, -0.2, 1.2), Vector3(x1 + 0.2, 0, -9.6), flo)
	_span(r, Vector3(x0 - 0.2, 4.3, 1.2), Vector3(x1 + 0.2, 4.5, -3.0), ceil_m)
	_span(r, Vector3(x0 - 0.2, 2.4, -3.0), Vector3(x1 + 0.2, 2.6, -9.6), ceil_m)
	_span(r, Vector3(x0 - 0.2, 2.4, -3.0), Vector3(x1 + 0.2, 4.3, -3.2), wall)       # the header
	_wall_x(r, x0, -1, 1.2, -9.6, 0, 4.3, wall)
	_wall_x(r, x1, 1, 1.2, -9.6, 0, 4.3, wall)
	_wall_z(r, 1.2, 1, x0, x1, 0, 4.3, wall)
	_wall_z(r, -9.6, -1, x0, x1, 0, 2.4, wall)
	# The landing and nine steps down (0.18 m each), open on the left.
	var step_m := _wmat(5, Color(0.85, 0.82, 0.78))
	_span(r, Vector3(0.2, 1.65, 1.2), Vector3(x1, 1.8, -0.2), step_m)
	for i in 9:
		var top := 1.8 - 0.18 * (i + 1)
		var za := -0.2 - 0.28 * i
		_span(r, Vector3(0.2, top - 0.16, za), Vector3(x1, top, za - 0.28), step_m)
	# The rail down the open side.
	var rail := _flat(Color(0.30, 0.28, 0.26))
	var a := Vector3(0.22, 2.7, -0.2)
	var b := Vector3(0.22, 0.95, -2.7)
	var mid := (a + b) * 0.5
	var rb := _box(r, mid, Vector3(0.05, 0.05, a.distance_to(b)), rail)
	rb.rotation.x = -atan2(a.y - b.y, a.z - b.z)
	for p in [a, b]:
		_span(r, Vector3(0.2, p.y - 0.9, p.z - 0.025), Vector3(0.25, p.y, p.z + 0.025), rail)
	# B1: stock boxes, the mop bucket, the sealed door, the chair facing the
	# wall, the bucket, a dead tube, the wood door on.
	_decal(r, "res://art/props/stock_boxes.png", Vector3(x0 + 0.02, 0, -3.9), "left")
	_decal(r, "res://art/props/mop_bucket.png", Vector3(x0 + 0.35, 0, -4.7), "left", Color(0.9, 0.9, 0.9))
	_door_left(r, x0, -5.5, Color(0.55, 0.55, 0.6))
	var plank := _tmat("res://art/props/plank.png")
	for k in 3:
		_quad(r, Vector3(x0 + 0.04, 0.6 + k * 0.55, -5.5), Vector2(0.95, 0.2), plank, 90.0).rotation_degrees.z = [8.0, -6.0, 3.0][k]
	_chair(r, Vector3(0.75, 0, -6.6), -90.0)
	_cyl(r, Vector3(0.9, 0.17, -7.7), 0.17, 0.14, 0.34, _flat(Color(0.32, 0.36, 0.42)))
	_box(r, Vector3(0, 2.36, -5.2), Vector3(0.12, 0.05, 1.2), _flat(Color(0.55, 0.56, 0.52)))
	_door_left(r, x0, -8.4, Color(0.62, 0.48, 0.34))
	_decal(r, "res://art/props/vent.png", Vector3(x1 - 0.02, 1.9, -7.2), "right")
	# The camera: down the stairs, a glance into the room, on.
	var keys := [
		[0.0, Vector3(0.8, 3.38, 0.75), 0.0, -18.0],
		[0.6, Vector3(0.8, 3.33, 0.25), 3.0, -24.0],
		[1.5, Vector3(0.8, 2.62, -0.95), 16.0, -26.0],
		[2.4, Vector3(0.8, 1.92, -2.05), 6.0, -14.0],
		[3.0, Vector3(0.7, EYE, -2.95), -4.0, -6.0],
	]
	if spot_sec == "B1":
		# Looked back under the stairs (the spot you hid in). Someone's in it.
		# (From the open side of the stairs: you can see right under them.)
		keys += [
			[3.7, Vector3(-0.7, EYE, -3.4), -150.0, -12.0],
			[4.4, Vector3(-0.85, EYE, -3.5), -157.0, -12.0],
			[5.2, Vector3(-0.4, EYE, -4.2), -30.0, -6.0],
		]
		_hide_figure(r, Vector3(0.85, 0, 0.55), 4.2, "under the stairs (B1)", 0.72, Vector3(-1.6, 0, -9.6), Vector3(0.2, 3, -2.7))
		_focus_hunts.append([3.7, 0.9, 0.7])
	else:
		keys += [
			[3.9, Vector3(0.4, EYE, -4.3), 24.0, -4.0],
			[4.6, Vector3(0.3, EYE, -5.4), -20.0, -8.0],
			[5.2, Vector3(0.2, EYE, -6.3), -6.0, -6.0],
		]
	clips.append({"id": "stairs + B1", "t0": 0.0, "t1": 5.2, "root": r, "keys": keys})


func _chair(r: Node3D, at: Vector3, yaw: float) -> void:
	var c := Node3D.new()
	c.position = at
	c.rotation_degrees.y = yaw
	r.add_child(c)
	var m := _flat(Color(0.62, 0.6, 0.55))
	_box(c, Vector3(0, 0.44, 0), Vector3(0.42, 0.05, 0.42), m)
	_box(c, Vector3(0, 0.72, 0.19), Vector3(0.42, 0.5, 0.04), m)
	for sx in [-0.18, 0.18]:
		for sz in [-0.18, 0.18]:
			_box(c, Vector3(sx, 0.21, sz), Vector3(0.03, 0.42, 0.03), m)


# ================================================================ clip 1: B3

func _clip_b3() -> void:
	var r := _clip_root(1)
	var wall := _wmat(2)
	var flo := _wmat(5)
	var ceil_m := _wmat(7)
	var x0 := -1.2
	var x1 := 1.2
	var h := 2.4
	_floor_ceil(r, x0, x1, 1.0, -10.8, h, flo, null)
	_wall_x(r, x0, -1, 1.0, -10.8, 0, h, wall)
	_wall_x(r, x1, 1, 1.0, -10.8, 0, h, wall)
	_wall_z(r, 1.0, 1, x0, x1, 0, h, wall)
	# The end wall and the boarded panel in it (a 0.6 x 1.2 hole at the floor).
	_wall_z(r, -10.6, -1, x0, x1, 0, h, wall, [[-0.3, 0.3, 1.2]])
	_span(r, Vector3(-0.5, -0.2, -10.8), Vector3(0.5, 0, -13.0), _wmat(6))
	_span(r, Vector3(-0.5, 1.2, -10.8), Vector3(0.5, 1.4, -13.0), _wmat(8))
	_wall_x(r, -0.3, -1, -10.8, -13.0, 0, 1.2, _wmat(3))
	_wall_x(r, 0.3, 1, -10.8, -13.0, 0, 1.2, _wmat(3))
	_wall_z(r, -13.0, -1, -0.5, 0.5, 0, 1.2, _wmat(3))
	var plank := _tmat("res://art/props/plank.png")
	_quad(r, Vector3(0.02, 0.95, -10.56), Vector2(0.82, 0.19), plank).rotation_degrees.z = -14.0
	_quad(r, Vector3(-0.18, 0.35, -10.55), Vector2(0.82, 0.19), plank).rotation_degrees.z = 62.0
	_quad(r, Vector3(0.0, 1.12, -10.55), Vector2(0.82, 0.19), plank).rotation_degrees.z = 4.0
	# The crouch: the ceiling drops to 1.3 m for 2.6 m, with a gap in it.
	var low := 1.45
	var gz0 := -4.2
	var gz1 := -5.2
	var gx0 := -0.5
	var gx1 := 0.5
	_span(r, Vector3(x0, low, -3.4), Vector3(x1, h, gz0), wall)
	_span(r, Vector3(x0, low, gz1), Vector3(x1, h, -6.0), wall)
	_span(r, Vector3(x0, low, gz0), Vector3(gx0, h, gz1), wall)
	_span(r, Vector3(gx1, low, gz0), Vector3(x1, h, gz1), wall)
	# The ceiling, round the gap (it goes on up).
	_span(r, Vector3(x0 - 0.2, h, 1.0), Vector3(x1 + 0.2, h + 0.2, gz0), ceil_m)
	_span(r, Vector3(x0 - 0.2, h, gz1), Vector3(x1 + 0.2, h + 0.2, -10.8), ceil_m)
	_span(r, Vector3(x0 - 0.2, h, gz0), Vector3(gx0, h + 0.2, gz1), ceil_m)
	_span(r, Vector3(gx1, h, gz0), Vector3(x1 + 0.2, h + 0.2, gz1), ceil_m)
	# The gap goes up through the slab, a dark shaft 1 m deep.
	var shaft := _wmat(2, Color(0.24, 0.22, 0.21))
	# The hole's own sides, lined dark (they face the light head on).
	_span(r, Vector3(gx0, low - 0.01, gz0), Vector3(gx1, h, gz0 - 0.02), shaft)
	_span(r, Vector3(gx0, low - 0.01, gz1 + 0.02), Vector3(gx1, h, gz1), shaft)
	_span(r, Vector3(gx0, low - 0.01, gz0), Vector3(gx0 + 0.02, h, gz1), shaft)
	_span(r, Vector3(gx1 - 0.02, low - 0.01, gz0), Vector3(gx1, h, gz1), shaft)
	_span(r, Vector3(gx0 - 0.2, h, gz0 + 0.2), Vector3(gx1 + 0.2, h + 1.1, gz0), shaft)
	_span(r, Vector3(gx0 - 0.2, h, gz1), Vector3(gx1 + 0.2, h + 1.1, gz1 - 0.2), shaft)
	_span(r, Vector3(gx0 - 0.2, h, gz0), Vector3(gx0, h + 1.1, gz1), shaft)
	_span(r, Vector3(gx1, h, gz0), Vector3(gx1 + 0.2, h + 1.1, gz1), shaft)
	_span(r, Vector3(gx0 - 0.2, h + 1.1, gz0 + 0.2), Vector3(gx1 + 0.2, h + 1.3, gz1 - 0.2), shaft)
	# Hidden #1: the Thing folded into the gap upside down, its eye hanging
	# just above the lip, looking down at whoever ducks under. Easy to miss.
	var t := _billboard(r, "res://art/tape/thing_low.png", Vector3(0.0, low + 0.75, -4.7), 62.0, PX * 0.72, true, true, Color(0.46, 0.45, 0.44))
	t.name = "CeilingThing"
	_hidden("ceiling", t, 7.5, "the Thing folded into the gap in B3's low ceiling", Vector3(-1.2, 0, -5.2), Vector3(1.2, 3, -3.4))
	# A dead tube, a vent, the boiler, FUSE BOX >.
	_box(r, Vector3(0.0, h - 0.04, -1.2), Vector3(0.12, 0.05, 1.2), _flat(Color(0.55, 0.56, 0.52)))
	_decal(r, "res://art/props/vent.png", Vector3(x1 - 0.02, 1.7, -7.0), "right")
	var rust := _flat(Color(0.42, 0.3, 0.22))
	_cyl(r, Vector3(0.68, 0.85, -8.0), 0.4, 0.42, 1.7, rust, Vector3.ZERO, 10)
	_cyl(r, Vector3(0.68, 1.72, -8.0), 0.2, 0.36, 0.12, rust, Vector3.ZERO, 10)
	_cyl(r, Vector3(0.68, 2.05, -8.0), 0.06, 0.06, 0.6, _flat(Color(0.3, 0.27, 0.24)))
	_box(r, Vector3(0.3, 0.7, -8.0), Vector3(0.05, 0.12, 0.12), _flat(Color(0.2, 0.2, 0.2)))
	_sign(r, Vector3(x0 + 0.03, 1.55, -8.7), "FUSE BOX >", 90.0)
	_decal(r, "res://art/props/breaker.png", Vector3(x0 + 0.03, 0.9, -9.5), "left", Color(0.8, 0.8, 0.8))
	var keys := [
		[5.2, Vector3(0.1, EYE, -0.6), 0.0, -4.0],
		[6.0, Vector3(0.0, EYE, -1.7), 12.0, -2.0],
		[6.8, Vector3(0.0, 1.3, -2.9), -2.0, 4.0],
		[7.5, Vector3(0.05, DUCK, -3.7), 2.0, 11.0],
		[8.2, Vector3(0.1, 0.96, -4.9), -6.0, 2.0],
		[9.0, Vector3(0.0, 1.05, -6.0), 4.0, -6.0],
		[9.6, Vector3(0.0, EYE, -7.0), 16.0, -2.0],
		[10.3, Vector3(0.1, EYE, -8.0), 36.0, 0.0],
		[10.9, Vector3(0.0, 1.35, -9.0), -4.0, -10.0],
		[11.4, Vector3(0.0, 1.05, -9.6), 0.0, -14.0],
	]
	clips.append({"id": "B3", "t0": 5.2, "t1": 11.4, "root": r, "keys": keys})
	_focus_hunts.append([10.0, 0.7, 0.45])


# ============================================================== clip 2: Z2-1

func _clip_z21() -> void:
	var r := _clip_root(2)
	var wall := _wmat(3)
	var flo := _wmat(6)
	var ceil_m := _wmat(8)
	var x0 := -1.2
	var x1 := 1.2
	var h := 3.0
	_span(r, Vector3(x0 - 0.2, -0.2, 1.2), Vector3(x1 + 0.2, 0, -10.6), flo)
	# The ceiling, with the ladder's hatch cut in it.
	_span(r, Vector3(x0 - 0.2, h, 1.2), Vector3(x1 + 0.2, h + 0.2, -7.3), ceil_m)
	_span(r, Vector3(x0 - 0.2, h, -8.3), Vector3(x1 + 0.2, h + 0.2, -10.6), ceil_m)
	_span(r, Vector3(-0.35, h, -7.3), Vector3(x1 + 0.2, h + 0.2, -8.3), ceil_m)
	var hatch := _wmat(3, Color(0.6, 0.55, 0.52))
	_wall_x(r, x0, -1, -7.3, -8.3, h, h + 1.6, hatch)
	_wall_x(r, -0.35, 1, -7.3, -8.3, h, h + 1.6, hatch)
	_wall_z(r, -7.3, 1, x0, -0.35, h, h + 1.6, hatch)
	_wall_z(r, -8.3, -1, x0, -0.35, h, h + 1.6, hatch)
	_span(r, Vector3(x0, h + 1.6, -7.3), Vector3(-0.35, h + 1.8, -8.3), hatch)
	# The walls: the pipe's mouth low in the left one.
	_wall_x(r, x0, -1, 1.2, -10.6, 0, h, wall, [[-1.95, -2.85, 0.95]])
	_wall_x(r, x1, 1, 1.2, -10.6, 0, h, wall)
	_wall_z(r, 1.2, 1, x0, x1, 0, h, wall, [[-0.3, 0.3, 1.2]])
	_wall_z(r, -10.6, -1, x0, x1, 0, h, wall)
	# The pipe (a hiding spot): a rusty mouth into a dark run behind the wall.
	var pipe_in := _flat(Color(0.16, 0.13, 0.11))
	_span(r, Vector3(x0 - 1.6, -0.2, -1.95), Vector3(x0, 0.02, -2.85), pipe_in)
	_span(r, Vector3(x0 - 1.6, 0.95, -1.95), Vector3(x0, 1.1, -2.85), pipe_in)
	_span(r, Vector3(x0 - 1.6, 0, -1.8), Vector3(x0, 0.95, -1.95), pipe_in)
	_span(r, Vector3(x0 - 1.6, 0, -2.85), Vector3(x0, 0.95, -3.0), pipe_in)
	_span(r, Vector3(x0 - 1.8, 0, -1.8), Vector3(x0 - 1.6, 1.1, -3.0), pipe_in)
	var rim := _flat(Color(0.4, 0.28, 0.2))
	_span(r, Vector3(x0, 0.93, -1.9), Vector3(x0 + 0.07, 1.03, -2.9), rim)
	_span(r, Vector3(x0, 0, -1.9), Vector3(x0 + 0.07, 1.0, -1.98), rim)
	_span(r, Vector3(x0, 0, -2.82), Vector3(x0 + 0.07, 1.0, -2.9), rim)
	if spot_sec == "Z2-1":
		# Someone standing in the pipe. Its head's in the wall.
		_hide_figure(r, Vector3(x0 - 0.55, 0, -2.4), 13.5, "standing in the pipe (Z2-1)", 0.8)
		_focus_hunts.append([13.0, 1.0, 0.65])
	# The vent (the teaching arm's), the cone, a tube, the ladder, the door on.
	_quad(r, Vector3(0.1, h - 0.01, -4.1), Vector2(0.6, 0.6), _tmat("res://art/props/grate.png", Color(0.7, 0.7, 0.7)), 0.0, 90.0)
	_cyl(r, Vector3(0.72, 0.25, -5.7), 0.03, 0.17, 0.5, _flat(Color(0.78, 0.36, 0.12)))
	_cyl(r, Vector3(0.72, 0.27, -5.7), 0.095, 0.105, 0.08, _flat(Color(0.82, 0.8, 0.74)))
	_box(r, Vector3(0.72, 0.015, -5.7), Vector3(0.4, 0.03, 0.4), _flat(Color(0.6, 0.28, 0.1)))
	_box(r, Vector3(0.0, h - 0.04, -6.0), Vector3(0.12, 0.05, 1.2), _flat(Color(0.55, 0.56, 0.52)))
	var steel := _flat(Color(0.36, 0.36, 0.38))
	for rz in [-7.55, -8.05]:
		_span(r, Vector3(x0 + 0.08, 0, rz - 0.025), Vector3(x0 + 0.14, h + 1.5, rz + 0.025), steel)
	var y := 0.3
	while y < h + 1.4:
		_span(r, Vector3(x0 + 0.09, y - 0.02, -8.05), Vector3(x0 + 0.13, y + 0.02, -7.55), steel)
		y += 0.3
	_door_left(r, x0, -9.8, Color(0.55, 0.55, 0.6))
	var keys := [
		[11.4, Vector3(0.0, EYE, 0.4), 0.0, -6.0],
		[12.2, Vector3(0.0, EYE, -0.8), 8.0, -8.0],
		[13.0, Vector3(0.1, EYE, -1.6), 40.0, -22.0],
		[13.7, Vector3(0.1, EYE, -2.3), 34.0, -18.0],
		[14.4, Vector3(0.0, EYE, -3.7), -6.0, 8.0],
		[15.0, Vector3(-0.1, EYE, -5.0), -24.0, -14.0],
		[15.7, Vector3(-0.3, EYE, -6.9), 30.0, 10.0],
		[16.3, Vector3(-0.5, EYE, -7.4), 70.0, 50.0],
		[17.0, Vector3(-0.5, EYE, -7.5), 76.0, 58.0],
	]
	if spot_sec == "Z2-1":
		keys[2] = [13.0, Vector3(0.3, EYE, -1.7), 62.0, -24.0]
		keys[3] = [13.8, Vector3(0.35, EYE, -1.95), 72.0, -25.0]
	clips.append({"id": "Z2-1", "t0": 11.4, "t1": 17.0, "root": r, "keys": keys})
	_focus_hunts.append([16.2, 0.8, 0.5])


# ================================== clip 3: Z2-3, Z2-4 and the room you're in

func _clip_long() -> void:
	var r := _clip_root(3)
	var wall := _wmat(3)
	var flo := _wmat(6)
	var ceil_m := _wmat(8)
	# ---- Z2-3: x -1.2..1.2, z 1.0..-12.0
	var x0 := -1.2
	var x1 := 1.2
	_span(r, Vector3(x0 - 0.2, -0.2, 1.0), Vector3(x1 + 0.2, 0, -12.0), flo)
	_span(r, Vector3(x0 - 0.2, 2.4, 1.0), Vector3(x1 + 0.2, 2.6, -7.4), ceil_m)
	_span(r, Vector3(x0 - 0.2, 3.6, -7.4), Vector3(x1 + 0.2, 3.8, -12.0), ceil_m)
	_span(r, Vector3(x0 - 0.2, 2.4, -7.4), Vector3(x1 + 0.2, 3.6, -7.6), wall)
	_wall_x(r, x0, -1, 1.0, -12.0, 0, 3.6, wall)
	_wall_x(r, x1, 1, 1.0, -12.0, 0, 3.6, wall)
	_wall_z(r, 1.0, 1, x0, x1, 0, 2.4, wall)
	_span(r, Vector3(x0, 1.3, -4.6), Vector3(x1, 2.4, -6.4), wall)             # the crouch
	# The radio on the floor (a red dot still on).
	var radio := _flat(Color(0.2, 0.2, 0.21))
	_box(r, Vector3(0.82, 0.1, -2.3), Vector3(0.34, 0.2, 0.13), radio, Vector3(0, -20, 0))
	_box(r, Vector3(0.92, 0.42, -2.32), Vector3(0.012, 0.46, 0.012), radio, Vector3(0, 0, -18))
	_box(r, Vector3(0.74, 0.12, -2.22), Vector3(0.1, 0.06, 0.012), _flat(Color(0.55, 0.5, 0.36)), Vector3(0, -20, 0))
	# The pallet leaning on the left wall (a hiding spot), a gap behind it.
	var wood := _flat(Color(0.42, 0.33, 0.22))
	var pal := Node3D.new()
	pal.position = Vector3(x0 + 0.42, 0, -8.4)
	pal.rotation_degrees = Vector3(0, 90, -12)
	r.add_child(pal)
	for k in 5:
		_box(pal, Vector3(-0.5 + k * 0.25, 0.6, 0), Vector3(0.13, 1.2, 0.03), wood)
	for yy in [0.12, 0.6, 1.08]:
		_box(pal, Vector3(0, yy, -0.05), Vector3(1.2, 0.1, 0.07), wood)
	if spot_sec == "Z2-3":
		_hide_figure(r, Vector3(x0 + 0.18, 0, -8.4), 22.6, "standing behind the pallet (Z2-3)", 0.6, Vector3(-1.2, 0, -12.0), Vector3(1.2, 3, -6.4))
		_focus_hunts.append([22.3, 0.9, 0.65])
	_box(r, Vector3(0.0, 3.56, -9.4), Vector3(0.12, 0.05, 1.2), _flat(Color(0.55, 0.56, 0.52)))
	# The low beam, then the tight door in the end wall, a dark slot over it.
	_span(r, Vector3(x0, 1.42, -10.25), Vector3(x1, 1.76, -10.6), _wmat(3, Color(0.75, 0.62, 0.5)))
	_wall_z(r, -12.0, -1, -1.5, 1.5, 0, 3.6, wall, [[-0.36, 0.36, 1.95]])
	var frame := _flat(Color(0.1, 0.1, 0.11))
	_span(r, Vector3(-0.42, 0, -11.95), Vector3(-0.36, 2.0, -12.05), frame)
	_span(r, Vector3(0.36, 0, -11.95), Vector3(0.42, 2.0, -12.05), frame)
	_span(r, Vector3(-0.42, 1.95, -11.95), Vector3(0.42, 2.02, -12.05), frame)
	_span(r, Vector3(-0.55, 2.1, -11.97), Vector3(0.55, 2.42, -11.99), _flat(Color(0.015, 0.012, 0.012)))
	# Hidden #3: two arms hanging out of the slot, down over the doorway.
	# (Hung by their roots: the png's row 4 is the top of the arm.)
	var arm_mod := Color(0.85, 0.8, 0.8)
	var al := _billboard(r, "res://art/tape/arm.png", Vector3(-0.27, 2.3, -11.9), 4.0, 0.0135, true, false, arm_mod)
	var ar := _billboard(r, "res://art/tape/arm.png", Vector3(0.25, 2.3, -11.9), 4.0, 0.0125, true, false, arm_mod)
	ar.flip_h = true
	al.name = "ArmL"
	ar.name = "ArmR"
	_hidden("arms", al, 24.8, "two arms hanging over Z2-3's tight doorway", Vector3(-1.2, 0, -12.0), Vector3(1.2, 4, -6.4))
	# ---- Z2-4: x -1.5..1.5, z -12.0..-26.0, 3.6 m tall
	var X0 := -1.5
	var X1 := 1.5
	_span(r, Vector3(X0 - 0.2, -0.2, -12.0), Vector3(X1 + 0.2, 0, -26.2), flo)
	_span(r, Vector3(X0 - 0.2, 3.6, -12.0), Vector3(X1 + 0.2, 3.8, -26.2), ceil_m)
	_wall_x(r, X0, -1, -12.0, -26.2, 0, 3.6, wall, [[-18.85, -19.75, 2.0]])
	_wall_x(r, X1, 1, -12.0, -26.2, 0, 3.6, wall)
	_wall_z(r, -26.0, -1, X0, X1, 0, 3.6, wall)
	# The tarp (the hiding lesson's spot): a frame under a blue tarp, the
	# front hanging open in the middle.
	var tarp := _flat(Color(0.13, 0.2, 0.27))
	var tz0 := -12.9
	var tz1 := -14.2
	_span(r, Vector3(X0, 1.75, tz0), Vector3(X0 + 0.8, 1.8, tz1), tarp)
	_span(r, Vector3(X0 + 0.78, 0.05, tz0), Vector3(X0 + 0.8, 1.78, tz0 - 0.25), tarp)
	_span(r, Vector3(X0 + 0.78, 0.05, tz1 + 0.25), Vector3(X0 + 0.8, 1.78, tz1), tarp)
	_span(r, Vector3(X0, 0.05, tz0 + 0.02), Vector3(X0 + 0.8, 1.78, tz0), tarp)
	_span(r, Vector3(X0, 0.05, tz1), Vector3(X0 + 0.8, 1.78, tz1 - 0.02), tarp)
	_span(r, Vector3(X0 + 0.8, 1.62, tz0 - 0.2), Vector3(X0 + 0.82, 1.78, tz1 + 0.2), tarp)
	if spot_sec == "Z2-4":
		_hide_figure(r, Vector3(X0 + 0.52, 0, (tz0 + tz1) * 0.5), 26.4, "standing under the tarp (Z2-4, the hiding lesson's spot)", 0.5, Vector3(-0.7, 0, -26.0), Vector3(1.5, 4, -12.05))
		_focus_hunts.append([25.9, 1.0, 0.55])
	# The clock, stopped at 2:14.
	var clock := Node3D.new()
	clock.position = Vector3(X0 + 0.03, 2.25, -15.0)
	clock.rotation_degrees = Vector3(0, 0, -90)
	r.add_child(clock)
	_cyl(clock, Vector3.ZERO, 0.17, 0.17, 0.05, _flat(Color(0.25, 0.24, 0.22)), Vector3.ZERO, 12)
	_cyl(clock, Vector3(0, 0.03, 0), 0.145, 0.145, 0.02, _flat(Color(0.78, 0.76, 0.68)), Vector3.ZERO, 12)
	var hand := _flat(Color(0.06, 0.05, 0.05))
	var hh := Node3D.new()
	hh.position = Vector3(0, 0.045, 0)
	clock.add_child(hh)
	_box(hh, Vector3(0, 0, -0.05), Vector3(0.016, 0.01, 0.1), hand)
	hh.rotation_degrees.y = 90.0 + (2.0 + 14.0 / 60.0) * 30.0
	var mh := Node3D.new()
	mh.position = Vector3(0, 0.045, 0)
	clock.add_child(mh)
	_box(mh, Vector3(0, 0, -0.065), Vector3(0.012, 0.01, 0.13), hand)
	mh.rotation_degrees.y = 90.0 + 14.0 * 6.0
	# The metal door, the ajar one (the room you're in), a dead worklight,
	# a pipe along the ceiling, and at the far end the door that creaked.
	_door_left(r, X0, -16.9, Color(0.5, 0.55, 0.6))
	_door_left(r, X0, -19.3, Color(0.62, 0.58, 0.52), 76.0)
	var stand := _flat(Color(0.22, 0.22, 0.2))
	_span(r, Vector3(X1 - 0.5, 0, -21.02), Vector3(X1 - 0.46, 1.5, -20.98), stand)
	_box(r, Vector3(X1 - 0.48, 1.6, -21.0), Vector3(0.3, 0.22, 0.12), _flat(Color(0.55, 0.45, 0.12)), Vector3(0, 30, 0))
	_box(r, Vector3(X1 - 0.48, 1.6, -20.93), Vector3(0.24, 0.16, 0.01), _flat(Color(0.3, 0.3, 0.28)), Vector3(0, 30, 0))
	_cyl(r, Vector3(X1 - 0.3, 3.25, -19.0), 0.07, 0.07, 14.0, _flat(Color(0.3, 0.26, 0.22)), Vector3(90, 0, 0))
	var far := _quad(r, Vector3(0.3, 0.98, -25.99), Vector2(0.86, 1.96), _tmat("res://art/props/door.png", Color(0.58, 0.55, 0.52)))
	far.name = "CreakedDoor"
	_span(r, Vector3(-0.17, 0, -25.98), Vector3(-0.12, 2.0, -25.96), _flat(Color(0.0, 0.0, 0.0)))
	# Hidden #4: the Thing, dead still at the far end, by the door that creaked,
	# just at the edge of the fog. You can't miss it. The camera holds on it.
	var t := _billboard(r, "res://art/tape/thing_tall.png", Vector3(0.05, 0, -24.3), 110.0, PX * 0.98, false, false, Color(0.7, 0.68, 0.66))
	t.name = "EndThing"
	_hidden("end", t, 30.8, "the Thing standing dead still at the far end of Z2-4, by the door that creaked", Vector3(-1.5, 0, -26.0), Vector3(1.5, 4, -12.05))
	_focus_hunts.append([29.9, 1.6, 0.8])
	# ---- The room you're in right now (Z2-7): through the ajar door, along -X.
	_build_tape_room(r)
	# ---- The take.
	var keys := [
		[17.0, Vector3(0.0, EYE, 0.3), 0.0, -6.0],
		[17.9, Vector3(0.0, EYE, -0.9), -32.0, -34.0],
		[18.7, Vector3(0.05, EYE, -2.4), -12.0, -10.0],
		[19.4, Vector3(0.0, 1.45, -3.6), 6.0, -2.0],
		[20.1, Vector3(0.0, DUCK, -4.5), 0.0, 4.0],
		[21.2, Vector3(0.05, DUCK, -6.2), -4.0, -2.0],
		[21.8, Vector3(0.0, 1.5, -7.0), 18.0, -4.0],
		[22.5, Vector3(0.1, EYE, -7.9), 50.0, -10.0],
		[23.1, Vector3(0.15, EYE, -8.7), 22.0, -4.0],
		[23.7, Vector3(0.0, 1.2, -9.9), 0.0, 2.0],
		[24.2, Vector3(0.0, 1.15, -10.6), 0.0, 8.0],
		[24.8, Vector3(0.0, EYE, -11.3), 0.0, 10.0],
		[25.4, Vector3(0.3, EYE, -12.2), 26.0, -6.0],
		[26.0, Vector3(0.7, EYE, -12.4), 58.0, -15.0],
		[26.7, Vector3(0.8, EYE, -12.6), 60.0, -14.0],
		[27.5, Vector3(0.5, EYE, -13.9), 58.0, 15.0],
		[28.4, Vector3(0.05, EYE, -15.4), 6.0, -4.0],
		[29.2, Vector3(0.0, EYE, -16.7), 8.0, -3.0],
		[29.9, Vector3(-0.05, EYE, -17.5), 0.0, -3.0],
		[30.8, Vector3(-0.05, EYE, -17.6), -2.0, -2.0],
		[31.4, Vector3(-0.1, EYE, -17.75), 2.0, -3.0],
		[32.0, Vector3(-0.35, EYE, -18.75), 42.0, -4.0],
		[32.6, Vector3(-1.0, EYE, -19.3), 88.0, -4.0],
		[33.3, Vector3(-2.1, EYE, -19.35), 90.0, -6.0],
		[33.9, Vector3(-2.9, 1.1, -19.4), 92.0, 4.0],
		[34.5, Vector3(-3.6, 1.4, -19.45), 90.0, -2.0],
		[35.5, Vector3(-4.6, EYE, -19.45), 86.0, -4.0],
		[36.8, Vector3(-5.8, EYE, -19.5), 90.0, -6.0],
		[38.0, Vector3(-6.45, 1.62, -19.5), 90.0, -8.0],
		[38.6, Vector3(-6.7, 1.63, -19.5), 90.0, -10.0],
		[LENGTH, Vector3(-6.74, 1.63, -19.5), 90.0, -10.0],
	]
	if crouched:
		# He's crouched at the shelf: the camera comes down to look at him.
		for k in keys:
			if k[0] >= 37.0:
				k[1].y = 1.3
				k[3] = -22.0
	clips.append({"id": "Z2-3 > Z2-4 > the room you're in", "t0": 17.0, "t1": LENGTH + 1.0, "root": r, "keys": keys})
	_focus_hunts.append([34.6, 1.4, 0.55])
	_focus_hunts.append([36.6, 1.6, 0.5])


func _build_tape_room(r: Node3D) -> void:
	var wall := _wmat(3)
	var flo := _wmat(6)
	var ceil_m := _wmat(8)
	var zl := -18.3
	var zr := -20.7
	var xe := -8.0
	var h := 3.0
	_span(r, Vector3(xe - 0.2, -0.2, zl + 0.2), Vector3(-1.5, 0, zr - 0.2), flo)
	_span(r, Vector3(xe - 0.2, h, zl + 0.2), Vector3(-1.5, h + 0.2, zr - 0.2), ceil_m)
	_wall_z(r, zl, 1, xe, -1.7, 0, h, wall)
	_wall_z(r, zr, -1, xe, -1.7, 0, h, wall)
	_wall_x(r, xe, -1, zl, zr, 0, h, wall)
	# The low beam just inside the door.
	_span(r, Vector3(-3.25, 1.42, zl), Vector3(-2.95, 1.76, zr), _wmat(3, Color(0.75, 0.62, 0.5)))
	# The cupboard (the way out, after).
	var cup := _flat(Color(0.33, 0.3, 0.26))
	_span(r, Vector3(-5.1, 0, zl), Vector3(-4.2, 1.95, zl - 0.5), cup)
	_span(r, Vector3(-4.66, 0.1, zl - 0.505), Vector3(-4.64, 1.85, zl - 0.51), _flat(Color(0.1, 0.09, 0.08)))
	_span(r, Vector3(-4.75, 0.95, zl - 0.51), Vector3(-4.72, 1.05, zl - 0.53), _flat(Color(0.6, 0.6, 0.55)))
	_span(r, Vector3(-4.58, 0.95, zl - 0.51), Vector3(-4.55, 1.05, zl - 0.53), _flat(Color(0.6, 0.6, 0.55)))
	_quad(r, Vector3(-5.6, 0.5, zr + 0.01), Vector2(0.6, 0.6), _tmat("res://art/props/grate.png", Color(0.7, 0.7, 0.7)))
	_quad(r, Vector3(xe + 0.01, 2.45, -19.0), Vector2(0.6, 0.6), _tmat("res://art/props/vent.png", Color(0.8, 0.8, 0.8)), 90.0)
	_cyl(r, Vector3(-4.8, 2.75, zr + 0.25), 0.07, 0.07, 6.2, _flat(Color(0.3, 0.26, 0.22)), Vector3(0, 0, 90))
	# The shelf on the end wall, and the camcorder on it, its little screen lit.
	var shelf_y := 1.22
	_span(r, Vector3(xe, shelf_y - 0.04, -19.1), Vector3(xe + 0.26, shelf_y, -19.95), _flat(Color(0.36, 0.25, 0.15)))
	for bz in [-19.2, -19.85]:
		_span(r, Vector3(xe, shelf_y - 0.2, bz - 0.015), Vector3(xe + 0.2, shelf_y - 0.04, bz + 0.015), _flat(Color(0.2, 0.2, 0.21)))
	var cc := Node3D.new()
	cc.position = Vector3(xe + 0.14, shelf_y, -19.5)
	r.add_child(cc)
	var body := _flat(Color(0.12, 0.12, 0.13))
	_box(cc, Vector3(0, 0.05, 0), Vector3(0.12, 0.1, 0.22), body)
	_cyl(cc, Vector3(0, 0.05, -0.14), 0.035, 0.04, 0.07, body, Vector3(90, 0, 0))
	var scr := _quad(cc, Vector3(0.07, 0.06, 0.06), Vector2(0.06, 0.05), null, 90.0)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_color = Color(0.5, 0.65, 0.9)
	scr.material_override = sm
	var glow := OmniLight3D.new()
	glow.position = Vector3(0.2, 0.1, 0.0)
	glow.omni_range = 1.4
	glow.light_energy = 0.7
	glow.light_color = Color(0.55, 0.7, 1.0)
	glow.light_specular = 0.0
	cc.add_child(glow)
	# Him.
	worker = _build_worker()
	worker.position = Vector3(xe + 0.55, 0, -19.5)
	worker.rotation_degrees.y = 90.0                  # facing the shelf (-X), back to the door
	r.add_child(worker)
	_hidden("him", worker_head, 38.9, "him, from behind, at the shelf", Vector3(-8.0, 0, -20.7), Vector3(-1.3, 4, -18.3))


## The worker: a low-poly man in his colours (dark polo, the yellow hi-vis
## stripe, dark trousers, dark hair), built facing -Z (his back is +Z).
## Standing or crouched, and his head turned the way you were facing.
func _build_worker() -> Node3D:
	var w := Node3D.new()
	w.name = "Worker"
	var polo := _flat(C_POLO)
	var polo_d := _flat(C_POLO_DARK)
	var skin := _flat(C_SKIN)
	var skin_d := _flat(C_SKIN_DARK)
	var hair := _flat(C_HAIR)
	var trou := _flat(C_TROUSERS)
	var boots := _flat(C_BOOTS)
	var drop := 0.0
	if crouched:
		drop = 0.52
		for sx in [-0.1, 0.1]:
			_box(w, Vector3(sx, 0.05, -0.36), Vector3(0.14, 0.1, 0.27), boots)
			_box(w, Vector3(sx, 0.3, -0.36), Vector3(0.15, 0.48, 0.16), trou)          # shins
			_box(w, Vector3(sx, 0.5, -0.16), Vector3(0.15, 0.16, 0.44), trou)          # thighs
	else:
		for sx in [-0.1, 0.1]:
			_box(w, Vector3(sx, 0.05, -0.03), Vector3(0.14, 0.1, 0.27), boots)
			_box(w, Vector3(sx, 0.47, 0.0), Vector3(0.15, 0.76, 0.17), trou)
	var upper := Node3D.new()
	upper.position = Vector3(0, -drop, 0)
	if crouched:
		upper.rotation_degrees.x = -10.0
	w.add_child(upper)
	_box(upper, Vector3(0, 0.86, 0), Vector3(0.45, 0.05, 0.25), polo_d)                # belt
	_box(upper, Vector3(0, 1.15, 0), Vector3(0.44, 0.58, 0.24), polo)                   # torso
	_box(upper, Vector3(0, 1.25, 0), Vector3(0.452, 0.065, 0.252), _flat(C_STRIPE))    # the stripe
	_box(upper, Vector3(0, 1.45, 0.01), Vector3(0.22, 0.04, 0.2), polo_d)              # collar
	for sx in [-1.0, 1.0]:
		_box(upper, Vector3(sx * 0.285, 1.29, 0.0), Vector3(0.12, 0.3, 0.14), polo)     # sleeves
		_box(upper, Vector3(sx * 0.285, 1.07, -0.08), Vector3(0.1, 0.26, 0.1), skin, Vector3(-38, 0, 0))
		_box(upper, Vector3(sx * 0.2, 0.98, -0.24), Vector3(0.09, 0.08, 0.1), skin_d)   # hands at the shelf
	_box(upper, Vector3(0, 1.49, 0), Vector3(0.11, 0.08, 0.11), skin_d)                 # neck
	var head := Node3D.new()
	head.position = Vector3(0, 1.52, 0)
	upper.add_child(head)
	_box(head, Vector3(0, 0.12, -0.01), Vector3(0.19, 0.23, 0.21), skin)
	_box(head, Vector3(0, 0.12, -0.01), Vector3(0.17, 0.22, 0.17), skin, Vector3(0, 45, 0))
	_box(head, Vector3(0, 0.13, 0.085), Vector3(0.205, 0.22, 0.06), hair)              # the back of his head
	_box(head, Vector3(0, 0.15, 0.03), Vector3(0.165, 0.2, 0.165), hair, Vector3(0, 45, 0))
	_box(head, Vector3(0, 0.215, 0.0), Vector3(0.17, 0.06, 0.17), hair, Vector3(0, 45, 0))
	_box(head, Vector3(0, 0.235, -0.005), Vector3(0.205, 0.05, 0.225), hair)          # top
	_box(head, Vector3(-0.045, 0.02, 0.1), Vector3(0.07, 0.05, 0.03), hair)           # the nape, uneven
	_box(head, Vector3(0.05, 0.035, 0.1), Vector3(0.06, 0.04, 0.03), hair)
	_box(head, Vector3(0.02, 0.27, 0.03), Vector3(0.1, 0.035, 0.12), hair, Vector3(8, 10, 0))
	for sx in [-1.0, 1.0]:
		_box(head, Vector3(sx * 0.1, 0.18, 0.03), Vector3(0.012, 0.1, 0.12), hair)      # above the ears
		_box(head, Vector3(sx * 0.1, 0.1, 0.0), Vector3(0.018, 0.05, 0.035), skin_d)    # ears
	# Facing: right (into the room, at the shelf) is his back square to you,
	# head down at the little screen. Left (back towards the door, towards
	# you) can't be literal or you'd see his face: his head's turned most of
	# the way round over his shoulder instead, about to look.
	if facing < 0:
		w.rotation_degrees.y = 0.0
		upper.rotation_degrees.y = 14.0
		head.rotation_degrees = Vector3(0, 58.0, 0)
	else:
		head.rotation_degrees = Vector3(-14.0, -4.0, 0)
	worker_head = head
	return w


# ===================================================== the path and the hand

func _build_tables() -> void:
	var n := int(ceil(LENGTH * TABLE_HZ)) + 2
	_dist.resize(n)
	var d := 0.0
	var prev := Vector3.INF
	var prev_clip := -1
	for i in n:
		var t := float(i) / TABLE_HZ
		var ci := clip_index(t)
		var p: Vector3 = _base(t)[0]
		if ci != prev_clip:
			d = 0.0
			prev = p
			prev_clip = ci
		d += p.distance_to(prev)
		prev = p
		_dist[i] = d
	# The cuts: a tear and roll either side of each.
	_glitches = [[0.0, 0.55, 1.0]]
	for c in clips:
		if c.t0 > 0.0:
			_glitches.append([c.t0, 0.32, 1.0])
	_glitches += [[9.3, 0.08, 0.3], [14.8, 0.1, 0.35], [28.6, 0.07, 0.25], [35.9, 0.09, 0.3]]


func clip_index(t: float) -> int:
	for i in clips.size():
		if t < clips[i].t1:
			return i
	return clips.size() - 1


func clip_name(t: float) -> String:
	return str(clips[clip_index(t)].id)


## The camera's path without the hand: [global position, yaw, pitch].
func _base(t: float) -> Array:
	var c: Dictionary = clips[clip_index(t)]
	var keys: Array = c.keys
	var root: Node3D = c.root
	if t <= keys[0][0]:
		return [root.position + keys[0][1], keys[0][2], keys[0][3]]
	var last: Array = keys[keys.size() - 1]
	if t >= last[0]:
		return [root.position + last[1], last[2], last[3]]
	var i := 0
	while i < keys.size() - 2 and t >= keys[i + 1][0]:
		i += 1
	var k0: Array = keys[maxi(i - 1, 0)]
	var k1: Array = keys[i]
	var k2: Array = keys[i + 1]
	var k3: Array = keys[mini(i + 2, keys.size() - 1)]
	var dt: float = k2[0] - k1[0]
	var s: float = (t - k1[0]) / dt
	var out := []
	for f in [1, 2, 3]:
		var m1 = Vector3.ZERO if f == 1 else 0.0
		var m2 = Vector3.ZERO if f == 1 else 0.0
		if k0 != k1:
			m1 = (k2[f] - k0[f]) / (k2[0] - k0[0]) * dt
		if k3 != k2:
			m2 = (k3[f] - k1[f]) / (k3[0] - k1[0]) * dt
		var s2 := s * s
		var s3 := s2 * s
		out.append((2 * s3 - 3 * s2 + 1) * k1[f] + (s3 - 2 * s2 + s) * m1 + (-2 * s3 + 3 * s2) * k2[f] + (s3 - s2) * m2)
	out[0] = root.position + out[0]
	return out


## How far the camera has walked in this clip (m).
func dist(t: float) -> float:
	var f := clampf(t, 0.0, LENGTH) * TABLE_HZ
	var i := mini(int(f), _dist.size() - 2)
	return lerpf(_dist[i], _dist[i + 1], f - i)


func speed(t: float) -> float:
	if clip_index(t - 0.06) != clip_index(t + 0.06):
		return speed(t + 0.13) if clip_index(t) != clip_index(t - 0.06) else speed(t - 0.13)
	return absf(dist(t + 0.06) - dist(t - 0.06)) / 0.12


## Footstep count in this clip (a new one = a step sound).
func step_index(t: float) -> int:
	return int(dist(t) / STEP_M) + clip_index(t) * 1000


func _wob(x: float, s: float) -> float:
	return sin(x * 2.1 + s * 1.7) * 0.6 + sin(x * 3.7 + s * 4.3) * 0.3 + sin(x * 7.9 + s * 2.9) * 0.1


## The camera at t: the path, plus a hand holding it (bob, sway, a jolt on
## every footfall).
func pose(t: float) -> Transform3D:
	var b := _base(t)
	var pos: Vector3 = b[0]
	var yaw: float = b[1]
	var pitch: float = b[2]
	var d := dist(t)
	var sp := clampf(speed(t) / 1.3, 0.0, 1.0)
	var ph := fposmod(d, STEP_M) / STEP_M
	var foot := 1.0 if int(d / STEP_M) % 2 == 0 else -1.0
	var bob := (0.5 - absf(sin(ph * PI))) * 0.05 * sp
	var side := sin(ph * PI) * foot * 0.016 * sp
	var jolt := exp(-ph * 10.0) * 1.8 * sp
	yaw += _wob(t * 0.37, 1.0) * 1.7 + _wob(t * 1.3, 2.0) * 0.45
	pitch += _wob(t * 0.31, 3.0) * 1.2 + _wob(t * 1.1, 4.0) * 0.4 - jolt
	var roll := _wob(t * 0.27, 5.0) * 1.9 + side * 55.0
	var basis := Basis.from_euler(Vector3(deg_to_rad(pitch), deg_to_rad(yaw), deg_to_rad(roll)))
	pos += basis.y * bob + basis.x * side
	return Transform3D(basis, pos)


## The auto-focus: never quite sharp (it's VHS), and now and then it hunts.
func focus(t: float) -> float:
	var f := 0.1 + 0.05 * (0.5 + 0.5 * sin(t * 0.9))
	for h in _focus_hunts:
		var u: float = (t - h[0]) / h[1]
		if u > 0.0 and u < 1.0:
			f = maxf(f, h[2] * sin(u * PI) * (0.55 + 0.45 * sin((t - h[0]) * 13.0)))
	if t > 34.0:
		f = maxf(f, 0.2 + 0.05 * sin(t * 2.3))          # him: slightly out of focus
	return clampf(f, 0.0, 1.0)


## The camcorder's auto-iris: 1 normally; it closes down when something's
## close in the light (the tarp, the ceiling gap, the back of his head).
func exposure(t: float) -> float:
	var e := 1.0
	for w in [[7.2, 8.4, 0.75], [25.7, 27.0, 0.72], [36.6, 99.0, 0.3]]:
		var u: float = clampf(minf((t - w[0]) / 0.5, (w[1] - t) / 0.5), 0.0, 1.0)
		e = minf(e, lerpf(1.0, w[2], u))
	return e


func glitch(t: float) -> float:
	var g := 0.0
	for x in _glitches:
		var u: float = absf(t - x[0]) / x[1]
		if u < 1.0:
			g = maxf(g, x[2] * (1.0 - u))
	return g


func blue(t: float) -> float:
	return 1.0 if t >= BLUE_AT else 0.0


func apply(t: float) -> void:
	cam.global_transform = pose(t)
	var e := exposure(t)
	light.light_energy = LIGHT_E * e
	fill.light_energy = FILL_E * e
	# Each clip only exists while it's on screen (they're 80 m apart anyway).
	var ci := clip_index(t)
	for i in clips.size():
		clips[i].root.visible = i == ci


## The hidden things in frame right now (for F3 and the test).
func in_frame() -> Array:
	var out := []
	for h in hidden:
		var n: Node3D = h.node
		var root: Node3D = clips[clip_index_of(n)].root
		var from: AABB = h.from
		if n.is_visible_in_tree() and cam.is_position_in_frustum(n.global_position) \
				and from.has_point(root.to_local(cam.global_position)) \
				and cam.global_position.distance_to(n.global_position) < 8.6:     # (past that, the fog has it)
			out.append(h.id)
	return out


func clip_index_of(n: Node3D) -> int:
	for i in clips.size():
		if clips[i].root.is_ancestor_of(n):
			return i
	return 0

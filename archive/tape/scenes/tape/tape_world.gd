class_name TapeWorld
extends Node3D
## THE TAPE: the footage. One continuous take, filmed a few minutes from now by
## the worker himself, down zone 2's corridors. A small low-poly 3D world
## (PS1 / Backrooms: boxes and cylinders only, the game's own 16 px textures
## nearest-filtered, depth fog that eats everything past ~8 m). Nothing flat:
## no sprites, no billboards, no decals.
##
## The beats (the camera is scared the whole way):
##   a  0.0-12.0  nervous walking: short fast steps, stops to listen, looks
##                back over the shoulder, the torch hand checking corners
##   b 12.0-18.0  taps ahead. The Thing is wedged across the corridor at the
##                edge of the fog, still. The camera freezes, backs away
##   c 18.0-20.0  it moves: a lurch, limbs bracing
##   d 20.0-37.9  the chase: he turns and runs. Three looks back, each one
##                with it closer. The door he slams; it bursts through it
##   e 37.9-43.0  he trips. The camera on its side on the floor, his hand
##                dragged out of frame, its limbs planting past the lens
##   f 43.0-46.0  silence. Its head lowers into frame, looks into the lens.
##                Blue at 46 s.
##
## Everything is a pure function of tape time t (apply(t)): tests and the
## screenshot tool can seek anywhere. Built in code at start (no scene file),
## loads its textures with load(), freed with the tape's view.

const LENGTH := 47.0
const BLUE_AT := 46.0
## Dead silence before the head (the view cuts every sound, hiss too).
const SILENT_FROM := 43.0
const SILENT_TO := 44.5
const TABLE_HZ := 60.0
const TILE := 0.6
## The corridors: 1.9 m wide, 2.4 m to the ceiling (it barely fits).
const H := 2.4
const HALF_W := 0.95
const LIGHT_E := 2.6
const FILL_E := 0.3
## Beat times.
const T_TAPS := 12.0
const T_LURCH := 18.0
const T_RUN := 20.0
const T_SLAM := 29.88
const T_THUD := 30.25
const T_BURST := 30.85
const T_TRIP := 37.9
const T_LAND := 38.55
const T_DRAG := 40.0
const T_OVER := 41.4
const T_HEAD := 43.6
const T_HEAD_IN := 44.5
## Its hands slam down by the lens.
const T_SLAP_A := 41.85
const T_SLAP_B := 42.25
## Where the camera ends up: on its side on the floor (path terms: s, lat,
## height, yaw: 152 = looking back up the path, a little across it).
const CAM_REST_S := 62.42
const CAM_REST_LAT := 0.25
const CAM_REST_H := 0.09
const CAM_REST_YAW := 152.0
## Where his feet end up when he's down (before it drags him).
const FEET_S := 60.0
## How long the dropped torch is in the air.
const T_TORCH_LAND := 38.42

## The run's centreline (XZ): the far dead end of C1, the corner into C2, the
## corner into C3. s (metres along it) is how everything is placed.
const PATH_PTS := [Vector2(0.0, -16.0), Vector2(0.0, 11.95), Vector2(15.05, 11.95), Vector2(15.05, 48.0)]
const CORNER_R := 0.95
const PATH_DS := 0.05
## The free space (XZ rectangles: x0, x1, z0, z1) the limbs find walls in.
const ROOMS := [
	[-0.95, 0.95, -16.0, 12.9],          # C1, where it starts
	[-0.95, 16.0, 11.0, 12.9],           # C2, the door
	[14.1, 16.0, 11.0, 48.0],            # C3, where he falls
	[-3.2, -0.95, -2.6, -0.5],           # the side room off C1
]
## The door across C2 (he slams it, it comes through it).
const DOOR_X := 11.0
const DOOR_Z0 := 11.2
const DOOR_Z1 := 12.7
const DOOR_TOP := 2.1

## (The consts again, as members: the view reaches them through an untyped ref.)
var length := LENGTH
var blue_at := BLUE_AT
var silent_from := SILENT_FROM
var silent_to := SILENT_TO

var ctx: Dictionary = {}
var cam: Camera3D
## The torch: in his hand, then on the floor. The only light.
var torch: Node3D
var light: SpotLight3D
var fill: OmniLight3D
var door_pivot: Node3D
var door_s := 0.0
var filmer: TapeFilmer
var thing: TapeThing

var _ps1: Shader
var _white: ImageTexture
var _tiles: Image
var _atlas := {}
var _flats := {}
var _rng := RandomNumberGenerator.new()
var _pp := PackedVector2Array()          # the centreline, every PATH_DS
var _pd := PackedVector2Array()          # its direction there
var _dist := PackedFloat32Array()        # how far he's walked, every 1/TABLE_HZ s
var _phase := PackedFloat32Array()       # his step cycle (radians), the same
var _fall_keys: Array = []               # the camera after the trip
var _cam_rest := Transform3D.IDENTITY    # (where it lies, on its side)
var _hand_floor := Vector3.ZERO          # his left wrist, reaching for it
var _torch_floor := Transform3D.IDENTITY
var _torch_from := Transform3D.IDENTITY  # (the torch as he trips)


func build(context: Dictionary) -> void:
	ctx = context
	_rng.seed = 7341
	_ps1 = load("res://scenes/tape/ps1.gdshader")
	var w := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	w.fill(Color.WHITE)
	_white = ImageTexture.create_from_image(w)
	_tiles = (load("res://art/tiles/tiles.png") as Texture2D).get_image()
	if _tiles.is_compressed():
		_tiles.decompress()
	_tiles.convert(Image.FORMAT_RGBA8)
	_build_path()
	door_s = s_of(Vector3(DOOR_X, 0, 11.95))
	_build_camera()
	_build_set()
	filmer = TapeFilmer.new()
	add_child(filmer)
	filmer.build(self)
	thing = TapeThing.new()
	add_child(thing)
	thing.build(self)
	_build_tables()
	_build_fall()


# ================================================================== the camera

func _build_camera() -> void:
	cam = Camera3D.new()
	cam.fov = 56.0
	cam.near = 0.03
	cam.far = 40.0
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.0, 0.0, 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.29, 0.26)
	env.ambient_light_energy = 0.07
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.05, 0.045, 0.04)
	env.fog_light_energy = 1.0
	env.fog_density = 1.0
	env.fog_depth_begin = 1.4
	env.fog_depth_end = 8.6
	env.fog_depth_curve = 1.25
	env.fog_sky_affect = 0.0
	cam.environment = env
	add_child(cam)
	# The torch: weak, warm, a narrow-ish cone, and a little spill round it so
	# close walls don't fall to pure black. Nothing else down here is lit.
	torch = Node3D.new()
	torch.name = "Torch"
	add_child(torch)
	light = SpotLight3D.new()
	light.spot_range = 11.0
	light.spot_angle = 30.0
	light.spot_angle_attenuation = 1.4
	light.spot_attenuation = 0.55
	light.light_energy = LIGHT_E
	light.light_color = Color(1.0, 0.87, 0.68)
	light.light_specular = 0.6
	light.shadow_enabled = false
	torch.add_child(light)
	fill = OmniLight3D.new()
	fill.omni_range = 2.6
	fill.omni_attenuation = 1.6
	fill.light_energy = FILL_E
	fill.light_color = Color(1.0, 0.9, 0.75)
	fill.light_specular = 0.0
	fill.position = Vector3(0, 0, -0.25)
	torch.add_child(fill)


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


## A plain colour.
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


## A wall along Z at x, `thick` thick (centred on x + out_dir * thick/2), with
## door gaps: gaps = [[z_a, z_b, top]] (an opening from the floor to `top`).
func _wall_x(r: Node3D, x: float, out_dir: float, z0: float, z1: float, y0: float, y1: float, mat: Material, gaps := [], thick := 0.2) -> void:
	var xc := x + out_dir * thick * 0.5
	var hw := thick * 0.5
	var cuts := []
	for g in gaps:
		cuts.append([maxf(g[0], g[1]), minf(g[0], g[1]), float(g[2])])
	cuts.sort_custom(func(a, b): return a[0] > b[0])
	var za := maxf(z0, z1)
	var zb := minf(z0, z1)
	var cur := za
	for c in cuts:
		if c[0] < cur - 0.001:
			_span(r, Vector3(xc - hw, y0, c[0]), Vector3(xc + hw, y1, cur), mat)
		if c[2] < y1:
			_span(r, Vector3(xc - hw, c[2], c[1]), Vector3(xc + hw, y1, c[0]), mat)
		cur = c[1]
	if cur > zb + 0.001:
		_span(r, Vector3(xc - hw, y0, zb), Vector3(xc + hw, y1, cur), mat)


## A wall across X at z (0.2 thick past z in out_dir), with gaps [[x_a, x_b, top]].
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


## Floor (top at y=0) and ceiling (bottom at H) over a rectangle.
func _floor_ceil(r: Node3D, x0: float, x1: float, z0: float, z1: float, floor_mat: Material, ceil_mat: Material) -> void:
	_span(r, Vector3(x0 - 0.2, -0.2, z0 - 0.2), Vector3(x1 + 0.2, 0, z1 + 0.2), floor_mat)
	_span(r, Vector3(x0 - 0.2, H, z0 - 0.2), Vector3(x1 + 0.2, H + 0.2, z1 + 0.2), ceil_mat)


# ================================================================== the set

func _build_set() -> void:
	var r := Node3D.new()
	r.name = "Set"
	add_child(r)
	var wall := _wmat(3)
	var flo := _wmat(6)
	var ceil_m := _wmat(8)
	for rm in ROOMS:
		_floor_ceil(r, rm[0], rm[1], rm[2], rm[3], flo, ceil_m)
	# C1: the side room's doorway on the west, the dead end past where it waits.
	_wall_x(r, -0.95, -1, -16.0, 12.9, 0, H, wall, [[-2.3, -0.8, 2.1]])
	_wall_x(r, 0.95, 1, -16.0, 11.0, 0, H, wall)
	_wall_z(r, -16.0, -1, -0.95, 0.95, 0, H, wall)
	# C2 and C3.
	_wall_z(r, 12.9, 1, -0.95, 14.1, 0, H, wall)
	_wall_z(r, 11.0, -1, 0.95, 16.0, 0, H, wall)
	_wall_x(r, 16.0, 1, 11.0, 48.0, 0, H, wall)
	_wall_x(r, 14.1, -1, 12.9, 48.0, 0, H, wall)
	_wall_z(r, 48.0, 1, 14.1, 16.0, 0, H, wall)
	# The side room (junk the torch finds).
	_wall_x(r, -3.2, -1, -2.6, -0.5, 0, H, wall)
	_wall_z(r, -2.6, -1, -3.2, -0.95, 0, H, wall)
	_wall_z(r, -0.5, 1, -3.2, -0.95, 0, H, wall)
	var crate := _wmat(2, Color(0.62, 0.5, 0.36))
	_box(r, Vector3(-2.75, 0.3, -2.2), Vector3(0.6, 0.6, 0.6), crate, Vector3(0, 8, 0))
	_box(r, Vector3(-2.7, 0.86, -2.15), Vector3(0.5, 0.52, 0.5), crate, Vector3(0, -12, 0))
	_box(r, Vector3(-2.0, 0.25, -2.3), Vector3(0.7, 0.5, 0.45), crate, Vector3(0, 3, 0))
	_chair(r, Vector3(-2.5, 0, -1.0), 140.0, true)
	# C1's own clutter: a metal door in the east wall (shut), a cone, a bucket,
	# a pallet against the wall, the pipe and dead tubes along the ceiling.
	var steel := _flat(Color(0.34, 0.36, 0.37))
	_span(r, Vector3(0.9, 0, 0.1), Vector3(0.95, 2.05, 1.05), _flat(Color(0.30, 0.34, 0.36)))
	_span(r, Vector3(0.88, 0.0, 0.05), Vector3(0.95, 2.1, 0.1), _flat(Color(0.1, 0.1, 0.11)))
	_span(r, Vector3(0.88, 0.0, 1.05), Vector3(0.95, 2.1, 1.1), _flat(Color(0.1, 0.1, 0.11)))
	_span(r, Vector3(0.88, 2.05, 0.05), Vector3(0.95, 2.12, 1.1), _flat(Color(0.1, 0.1, 0.11)))
	_box(r, Vector3(0.86, 1.0, 0.25), Vector3(0.05, 0.04, 0.16), steel)
	_cone(r, Vector3(-0.62, 0, 6.2))
	_cyl(r, Vector3(0.65, 0.17, 3.4), 0.17, 0.14, 0.34, _flat(Color(0.32, 0.36, 0.42)))
	_pallet(r, Vector3(-0.85, 0, 8.4), 90.0)
	_pallet(r, Vector3(0.82, 0, -7.0), -90.0)
	for zc in [-13.0, -8.0, -3.0, 2.0, 7.0]:
		_box(r, Vector3(0.0, H - 0.04, zc), Vector3(0.12, 0.05, 1.2), _flat(Color(0.55, 0.56, 0.52)))
	var pipe := _flat(Color(0.3, 0.26, 0.22))
	_cyl(r, Vector3(0.62, H - 0.18, -2.0), 0.07, 0.07, 28.0, pipe, Vector3(90, 0, 0))
	_cyl(r, Vector3(7.0, H - 0.18, 12.55), 0.07, 0.07, 15.0, pipe, Vector3(0, 0, 90))
	_cyl(r, Vector3(15.65, H - 0.18, 30.0), 0.07, 0.07, 36.0, pipe, Vector3(90, 0, 0))
	# The junk past where it waits: a stack of crates at the dead end.
	_box(r, Vector3(-0.4, 0.35, -15.5), Vector3(0.7, 0.7, 0.7), crate, Vector3(0, 10, 0))
	_box(r, Vector3(0.45, 0.3, -15.6), Vector3(0.6, 0.6, 0.6), crate, Vector3(0, -6, 0))
	# C2: the door, a dead work light, cable trays.
	_build_door(r)
	for xc in [3.0, 7.0, 13.0]:
		_box(r, Vector3(xc, H - 0.04, 11.95), Vector3(1.2, 0.05, 0.12), _flat(Color(0.55, 0.56, 0.52)))
	_worklight(r, Vector3(5.4, 0, 12.6))
	_box(r, Vector3(2.0, 0.3, 11.25), Vector3(0.7, 0.6, 0.4), crate, Vector3(0, 4, 0))
	# C3: where he falls. Clutter along the walls and the hose across the floor
	# he trips on.
	_pallet(r, Vector3(15.92, 0, 20.0), -90.0)
	_box(r, Vector3(14.45, 0.3, 24.5), Vector3(0.6, 0.6, 0.6), crate, Vector3(0, 12, 0))
	_cone(r, Vector3(15.7, 0, 34.5))
	for zc in [17.0, 22.0, 27.0, 32.0, 37.0]:
		_box(r, Vector3(15.05, H - 0.04, zc), Vector3(0.12, 0.05, 1.2), _flat(Color(0.55, 0.56, 0.52)))
	var hose := _flat(Color(0.18, 0.2, 0.16))
	var trip := path_pos(T_TRIP_S)
	_cyl(r, trip + Vector3(0, 0.035, -0.25), 0.035, 0.035, 1.9, hose, Vector3(0, 0, 90), 6)
	_cyl(r, trip + Vector3(0.62, 0.035, -0.05), 0.035, 0.035, 0.5, hose, Vector3(90, 30, 90), 6)


const T_TRIP_S := 60.35         # (where the hose lies: just past where he trips)


func _cone(r: Node3D, at: Vector3) -> void:
	_cyl(r, at + Vector3(0, 0.25, 0), 0.03, 0.17, 0.5, _flat(Color(0.78, 0.36, 0.12)))
	_cyl(r, at + Vector3(0, 0.27, 0), 0.095, 0.105, 0.08, _flat(Color(0.82, 0.8, 0.74)))
	_box(r, at + Vector3(0, 0.015, 0), Vector3(0.4, 0.03, 0.4), _flat(Color(0.6, 0.28, 0.1)))


func _pallet(r: Node3D, at: Vector3, yaw: float) -> void:
	var wood := _flat(Color(0.42, 0.33, 0.22))
	var pal := Node3D.new()
	pal.position = at
	pal.rotation_degrees = Vector3(0, yaw, -10)
	r.add_child(pal)
	for k in 5:
		_box(pal, Vector3(-0.5 + k * 0.25, 0.6, 0), Vector3(0.13, 1.2, 0.03), wood)
	for yy in [0.12, 0.6, 1.08]:
		_box(pal, Vector3(0, yy, -0.05), Vector3(1.2, 0.1, 0.07), wood)


func _chair(r: Node3D, at: Vector3, yaw: float, tipped := false) -> void:
	var c := Node3D.new()
	c.position = at
	c.rotation_degrees = Vector3(0, yaw, 80.0 if tipped else 0.0)
	if tipped:
		c.position.y = 0.22
	r.add_child(c)
	var m := _flat(Color(0.62, 0.6, 0.55))
	_box(c, Vector3(0, 0.44, 0), Vector3(0.42, 0.05, 0.42), m)
	_box(c, Vector3(0, 0.72, 0.19), Vector3(0.42, 0.5, 0.04), m)
	for sx in [-0.18, 0.18]:
		for sz in [-0.18, 0.18]:
			_box(c, Vector3(sx, 0.21, sz), Vector3(0.03, 0.42, 0.03), m)


func _worklight(r: Node3D, at: Vector3) -> void:
	var stand := _flat(Color(0.22, 0.22, 0.2))
	_span(r, at + Vector3(-0.02, 0, -0.02), at + Vector3(0.02, 1.5, 0.02), stand)
	for a in [0.0, 120.0, 240.0]:
		_box(r, at + Vector3(cos(deg_to_rad(a)) * 0.2, 0.05, sin(deg_to_rad(a)) * 0.2), Vector3(0.4, 0.03, 0.03), stand, Vector3(0, -a, 18))
	_box(r, at + Vector3(0, 1.6, 0), Vector3(0.3, 0.22, 0.12), _flat(Color(0.55, 0.45, 0.12)), Vector3(0, 200, 0))
	_box(r, at + Vector3(0.02, 1.6, -0.06), Vector3(0.24, 0.16, 0.01), _flat(Color(0.3, 0.3, 0.28)), Vector3(0, 200, 0))


## The door across C2: a heavy fire door in a steel frame, hinged on the north
## side, opening into C3's side (+X). It starts open, flat to the wall.
func _build_door(r: Node3D) -> void:
	var wall := _wmat(3)
	_wall_x(r, DOOR_X, 0, 11.0, 12.9, 0, H, wall, [[DOOR_Z0, DOOR_Z1, DOOR_TOP]], 0.16)
	var frame := _flat(Color(0.12, 0.12, 0.13))
	_span(r, Vector3(DOOR_X - 0.1, 0, DOOR_Z0), Vector3(DOOR_X + 0.1, DOOR_TOP, DOOR_Z0 + 0.05), frame)
	_span(r, Vector3(DOOR_X - 0.1, 0, DOOR_Z1 - 0.05), Vector3(DOOR_X + 0.1, DOOR_TOP, DOOR_Z1), frame)
	_span(r, Vector3(DOOR_X - 0.1, DOOR_TOP - 0.05, DOOR_Z0), Vector3(DOOR_X + 0.1, DOOR_TOP, DOOR_Z1), frame)
	door_pivot = Node3D.new()
	door_pivot.name = "Door"
	door_pivot.position = Vector3(DOOR_X + 0.04, 0, DOOR_Z1 - 0.05)
	r.add_child(door_pivot)
	var w := DOOR_Z1 - DOOR_Z0 - 0.1
	var leaf := _wmat(3, Color(0.55, 0.62, 0.6))
	_box(door_pivot, Vector3(0, 1.02, -w * 0.5), Vector3(0.05, 2.0, w), _flat(Color(0.33, 0.39, 0.38)))
	_box(door_pivot, Vector3(0, 1.02, -w * 0.5), Vector3(0.052, 1.9, w - 0.1), leaf)
	# The push bar (on the far side), a kick plate, a wired-glass slot.
	for side in [-1.0, 1.0]:
		_box(door_pivot, Vector3(side * 0.05, 1.0, -w * 0.55), Vector3(0.05, 0.06, w * 0.7), _flat(Color(0.5, 0.48, 0.42)))
		_box(door_pivot, Vector3(side * 0.03, 0.15, -w * 0.5), Vector3(0.012, 0.25, w - 0.08), _flat(Color(0.42, 0.42, 0.4)))
		_box(door_pivot, Vector3(side * 0.028, 1.55, -w * 0.5), Vector3(0.01, 0.4, 0.3), _flat(Color(0.03, 0.035, 0.04)))


# ================================================================= the path

## The centreline, sampled every PATH_DS: straight runs and rounded corners.
func _build_path() -> void:
	var raw := PackedVector2Array()
	var pts: Array = PATH_PTS
	raw.append(pts[0])
	for i in range(1, pts.size() - 1):
		var a: Vector2 = pts[i - 1]
		var c: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var d1 := (c - a).normalized()
		var d2 := (b - c).normalized()
		var p_in := c - d1 * CORNER_R
		# (the arc's centre: the inside corner, CORNER_R from both straights)
		var centre := c - d1 * CORNER_R + d2 * CORNER_R
		_line(raw, raw[raw.size() - 1], p_in)
		var v0 := p_in - centre
		var v1 := (c + d2 * CORNER_R) - centre
		var ang := v0.angle_to(v1)
		var steps := 40
		for k in range(1, steps + 1):
			raw.append(centre + v0.rotated(ang * float(k) / steps))
	_line(raw, raw[raw.size() - 1], pts[pts.size() - 1])
	# Resample evenly.
	_pp.clear()
	_pp.append(raw[0])
	var carry := 0.0
	for i in range(1, raw.size()):
		var a := raw[i - 1]
		var b := raw[i]
		var seg := a.distance_to(b)
		var at := PATH_DS - carry
		while at <= seg:
			_pp.append(a.lerp(b, at / seg))
			at += PATH_DS
		carry = seg - (at - PATH_DS)
	_pd.resize(_pp.size())
	for i in _pp.size():
		var j0 := maxi(i - 1, 0)
		var j1 := mini(i + 1, _pp.size() - 1)
		_pd[i] = (_pp[j1] - _pp[j0]).normalized()


func _line(raw: PackedVector2Array, a: Vector2, b: Vector2) -> void:
	var n := maxi(1, int(ceil(a.distance_to(b) / 0.02)))
	for k in range(1, n + 1):
		raw.append(a.lerp(b, float(k) / n))


func path_length() -> float:
	return (_pp.size() - 1) * PATH_DS


## The centreline's floor point at s.
func path_pos(s: float) -> Vector3:
	var f := clampf(s / PATH_DS, 0.0, _pp.size() - 1.001)
	var i := int(f)
	var p := _pp[i].lerp(_pp[i + 1], f - i)
	return Vector3(p.x, 0.0, p.y)


## The direction of +s at s (unit, flat).
func path_dir(s: float) -> Vector3:
	var f := clampf(s / PATH_DS, 0.0, _pp.size() - 1.001)
	var i := int(f)
	var d := _pd[i].lerp(_pd[i + 1], f - i).normalized()
	return Vector3(d.x, 0.0, d.y)


## A frame on the centreline at s: origin on the floor, -Z facing +s, +X to the
## right of it, +Y up.
func path_frame(s: float) -> Transform3D:
	var d := path_dir(s)
	var right := d.cross(Vector3.UP).normalized()
	return Transform3D(Basis(right, Vector3.UP, -d), path_pos(s))


## The path's yaw at s (degrees, Godot's: 0 faces -Z).
func path_yaw(s: float) -> float:
	var d := path_dir(s)
	return rad_to_deg(atan2(-d.x, -d.z))


## The s nearest a point (a brute scan: build time only).
func s_of(p: Vector3) -> float:
	var best := 0
	var bd := INF
	var q := Vector2(p.x, p.z)
	for i in _pp.size():
		var d := _pp[i].distance_squared_to(q)
		if d < bd:
			bd = d
			best = i
	return best * PATH_DS


## Is this point in the corridors' free space?
func is_free(p: Vector3) -> bool:
	if p.y <= 0.0 or p.y >= H:
		return false
	for rm in ROOMS:
		if p.x > rm[0] and p.x < rm[1] and p.z > rm[2] and p.z < rm[3]:
			return true
	return false


## Where a ray from `from` along `dir` first meets a wall, the floor or the
## ceiling (within `reach`): [point, normal]. The limbs plant there.
func surface_hit(from: Vector3, dir: Vector3, reach := 3.0) -> Array:
	var d := dir.normalized()
	var step := 0.04
	var a := from
	var dist := 0.0
	while dist < reach:
		var b := a + d * step
		if not is_free(b):
			for k in 5:
				var m := (a + b) * 0.5
				if is_free(m):
					a = m
				else:
					b = m
			return [a, _normal_at(a)]
		a = b
		dist += step
	return [a, -d]


## The surface normal near a point just inside the free space.
func _normal_at(p: Vector3) -> Vector3:
	var e := 0.05
	var best := Vector3.UP
	var bd := INF
	if p.y < e:
		return Vector3.UP
	if H - p.y < e:
		return Vector3.DOWN
	for n in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		for k in range(1, 6):
			if not is_free(p - n * e * k * 0.5):
				if k < bd:
					bd = k
					best = n
				break
	return best


# ============================================================ the tracks
# Keys: [t, value]. Smooth (monotone cubic: no overshoot on a hold).

## How far along the path he is (his body).
const S_KEYS := [
	[0.0, 18.0], [0.6, 17.8], [1.2, 17.35], [1.7, 17.0], [2.3, 16.75], [2.9, 16.55], [3.5, 16.1], [3.9, 15.95],
	[5.0, 15.9], [5.6, 15.45], [6.2, 14.9], [6.7, 14.55], [7.4, 14.4], [8.0, 13.9], [8.5, 13.55], [9.6, 13.5],
	[10.2, 13.0], [10.9, 12.45], [11.6, 11.95], [12.2, 11.7], [12.6, 11.65], [14.4, 11.65],
	[15.4, 11.95], [16.4, 12.35], [17.4, 12.7], [18.0, 12.85],
	[18.35, 13.1], [18.9, 13.45], [19.5, 13.7], [20.1, 14.0], [20.7, 14.9], [21.3, 16.3], [22.0, 18.2],
	[23.0, 21.0], [23.6, 22.6], [24.4, 24.8], [25.3, 27.4], [26.2, 29.8], [27.2, 32.6], [27.9, 34.5],
	[28.6, 36.5], [29.2, 38.5], [29.5, 39.55], [29.75, 39.85], [29.95, 39.95], [30.35, 40.25], [30.85, 40.55],
	[31.15, 40.8], [31.6, 41.75], [32.1, 43.2], [33.0, 46.2], [34.0, 49.1], [34.6, 50.8], [35.4, 52.9],
	[36.0, 54.6], [37.0, 57.5], [37.9, 60.1],
]
## Which way his body faces (degrees of yaw from facing +s; 180 = facing back
## up the path, towards where it waits).
const FACE_KEYS := [
	[0.0, 180.0], [19.5, 180.0], [20.4, 0.0], [29.45, 0.0], [29.75, -180.0], [30.95, -180.0], [31.3, -360.0],
	[60.0, -360.0],
]
## How far right of the centreline (metres, + = right of +s).
const LAT_KEYS := [
	[0.0, 0.05], [2.0, -0.18], [3.6, -0.1], [6.6, 0.22], [8.2, 0.05], [12.0, 0.0], [18.0, 0.05],
	[20.5, 0.0], [23.0, 0.2], [25.0, -0.25], [26.4, 0.0], [28.0, 0.25], [29.5, 0.1], [31.6, -0.2],
	[33.5, 0.25], [35.5, -0.15], [37.9, 0.1],
]
## The camera's aim on top of his body: yaw (+ = left), pitch (+ = up).
const CYAW_KEYS := [
	[0.0, 0.0], [1.7, 0.0], [2.1, -48.0], [2.7, -52.0], [3.1, -6.0], [3.9, 0.0],
	[4.3, 0.0], [4.6, 152.0], [5.05, 158.0], [5.45, 2.0], [6.1, 0.0], [6.5, 44.0], [7.2, 50.0], [7.6, 0.0],
	[9.0, 0.0], [9.3, -150.0], [9.85, -156.0], [10.25, 0.0], [12.0, 0.0],
	[12.4, 2.0], [18.0, 0.0],
	# the run: walls, then look back 1
	[20.6, 0.0], [21.8, -14.0], [22.3, 62.0], [22.7, 8.0], [23.25, 0.0], [23.5, 164.0], [24.15, 168.0], [24.45, 4.0],
	[25.0, -6.0], [25.6, -66.0], [26.0, 0.0], [26.9, 0.0],
	# look back 2 (round the corner)
	[27.1, 168.0], [27.8, 172.0], [28.05, 6.0], [28.7, 0.0], [29.4, 0.0],
	# the door, the burst
	[29.75, 0.0], [30.9, 0.0],
	[31.2, 0.0], [32.2, 58.0], [32.5, 4.0], [33.6, -8.0], [34.45, 0.0], [34.7, 166.0], [35.3, 172.0], [35.6, 4.0],
	[36.2, -68.0], [36.6, -8.0], [37.9, 0.0],
]
const CPITCH_KEYS := [
	[0.0, -7.0], [2.1, -16.0], [3.1, -6.0], [4.2, 3.0], [4.6, -10.0], [5.45, -4.0], [6.5, -14.0], [7.6, -4.0],
	[8.6, 4.0], [9.3, -8.0], [10.25, -4.0], [12.0, -3.0],
	[12.4, -1.0], [14.4, 0.0], [18.0, -1.0],
	[18.3, 4.0], [19.6, -2.0], [20.2, -24.0], [20.7, -6.0],
	[21.5, -72.0], [21.9, -60.0], [22.3, -12.0], [23.25, -6.0], [23.5, -12.0], [24.45, -8.0],
	[24.8, -64.0], [25.2, -58.0], [25.6, -10.0], [26.9, -6.0], [27.1, -10.0], [28.05, -8.0],
	[28.4, -76.0], [28.75, -70.0], [29.2, -14.0], [29.75, -8.0], [30.9, -4.0],
	[31.2, -18.0], [32.2, -10.0], [33.2, -12.0], [33.5, -66.0], [33.9, -60.0], [34.45, -8.0], [34.7, -14.0],
	[35.6, -6.0], [36.2, -12.0], [36.9, -58.0], [37.3, -20.0], [37.9, -14.0],
]
## The camera's height (it's held in front of his chest).
const CH_KEYS := [
	[0.0, 1.62], [12.0, 1.62], [12.6, 1.66], [18.0, 1.62], [20.6, 1.53], [37.9, 1.52],
]
## The torch hand, against the camera: the wrist (x, y, z: camera space) and
## where it points (yaw, pitch off the camera's aim). Low beside the camera
## (out of frame) most of the time; up into frame checking corners, pointing
## at it, shoving the door.
const TORCH_KEYS := [
	[0.0, -0.22, -0.28, -0.24, 0.0, 6.0], [1.6, -0.22, -0.28, -0.24, 0.0, 6.0],
	[2.0, -0.12, -0.11, -0.52, -6.0, 0.0], [2.7, -0.1, -0.09, -0.55, 8.0, -4.0], [3.2, -0.22, -0.27, -0.26, 0.0, 6.0],
	[6.3, -0.22, -0.27, -0.26, 0.0, 6.0], [6.6, -0.15, -0.07, -0.56, 14.0, -2.0], [7.25, -0.13, -0.05, -0.58, 26.0, -8.0],
	[7.7, -0.22, -0.27, -0.26, 0.0, 6.0], [12.2, -0.22, -0.27, -0.26, 0.0, 6.0],
	[12.7, -0.13, -0.11, -0.55, 0.0, 0.0], [18.0, -0.13, -0.1, -0.57, 0.0, 0.0],
	[18.3, -0.09, -0.03, -0.48, 4.0, 6.0], [19.5, -0.2, -0.2, -0.38, 0.0, 0.0],
	[20.4, -0.24, -0.3, -0.28, 0.0, 0.0], [29.5, -0.24, -0.3, -0.28, 0.0, 0.0],
	[29.7, 0.0, -0.12, -0.56, -10.0, 0.0], [29.9, 0.04, -0.1, -0.6, -6.0, 0.0],
	[30.2, -0.14, -0.13, -0.53, 0.0, 0.0], [30.85, -0.14, -0.12, -0.54, 0.0, 0.0],
	[31.1, -0.24, -0.3, -0.28, 0.0, 0.0], [37.9, -0.24, -0.3, -0.28, 0.0, 0.0],
]
## How hard his hand shakes: [t, tremble deg, run 0..1].
const SHAKE_KEYS := [
	[0.0, 1.1, 0.0], [12.0, 1.0, 0.0], [12.5, 0.45, 0.0], [14.4, 0.55, 0.0], [15.0, 1.4, 0.0], [18.0, 1.2, 0.0],
	[18.3, 3.0, 0.0], [19.5, 2.0, 0.2], [20.6, 2.2, 1.0], [29.4, 2.2, 1.0], [29.6, 1.6, 0.3], [30.0, 1.8, 0.0],
	[30.8, 1.6, 0.0], [31.0, 3.5, 0.4], [31.4, 2.4, 1.0], [37.9, 2.6, 1.0],
]


static func _kv(k: Array, comp: int) -> float:
	return float(k[1]) if comp < 0 else float(k[comp])


static func _hermite(keys: Array, t: float, comp := -1) -> float:
	var n := keys.size()
	if t <= float(keys[0][0]):
		return _kv(keys[0], comp)
	if t >= float(keys[n - 1][0]):
		return _kv(keys[n - 1], comp)
	var i := 0
	while i < n - 2 and t >= float(keys[i + 1][0]):
		i += 1
	var t1: float = keys[i][0]
	var t2: float = keys[i + 1][0]
	var y1 := _kv(keys[i], comp)
	var y2 := _kv(keys[i + 1], comp)
	var dt := t2 - t1
	var d := (y2 - y1) / dt
	var m1 := 0.0
	var m2 := 0.0
	if i > 0:
		var d0 := (y1 - _kv(keys[i - 1], comp)) / (t1 - float(keys[i - 1][0]))
		m1 = 0.0 if d0 * d <= 0.0 else 2.0 / (1.0 / d0 + 1.0 / d)
	if i + 2 < n:
		var d2 := (_kv(keys[i + 2], comp) - y2) / (float(keys[i + 2][0]) - t2)
		m2 = 0.0 if d2 * d <= 0.0 else 2.0 / (1.0 / d + 1.0 / d2)
	var s := (t - t1) / dt
	var s2 := s * s
	var s3 := s2 * s
	return (2 * s3 - 3 * s2 + 1) * y1 + (s3 - 2 * s2 + s) * m1 * dt + (-2 * s3 + 3 * s2) * y2 + (s3 - s2) * m2 * dt


func body_s(t: float) -> float:
	return _hermite(S_KEYS, minf(t, T_TRIP))


func _wob(x: float, s: float) -> float:
	return sin(x * 2.1 + s * 1.7) * 0.6 + sin(x * 3.7 + s * 4.3) * 0.3 + sin(x * 7.9 + s * 2.9) * 0.1


func _build_tables() -> void:
	var n := int(ceil(LENGTH * TABLE_HZ)) + 2
	_dist.resize(n)
	_phase.resize(n)
	var d := 0.0
	var ph := 0.0
	var prev := body_s(0.0)
	for i in n:
		var t := float(i) / TABLE_HZ
		var s := body_s(t)
		var dd := absf(s - prev)
		d += dd
		ph += dd / (2.0 * lerpf(0.55, 1.05, run_amount(t))) * TAU
		prev = s
		_dist[i] = d
		_phase[i] = ph


## How far he's walked or run (m): the step cycle.
func dist(t: float) -> float:
	var f := clampf(t, 0.0, LENGTH) * TABLE_HZ
	var i := mini(int(f), _dist.size() - 2)
	return lerpf(_dist[i], _dist[i + 1], f - i)


## His step cycle (radians: one turn = left and right foot).
func step_phase(t: float) -> float:
	var f := clampf(t, 0.0, LENGTH) * TABLE_HZ
	var i := mini(int(f), _phase.size() - 2)
	return lerpf(_phase[i], _phase[i + 1], f - i)


func speed(t: float) -> float:
	return absf(dist(t + 0.06) - dist(t - 0.06)) / 0.12


## His stride: short nervous steps walking, long ones running.
func step_len(t: float) -> float:
	return 0.55 if run_amount(t) < 0.5 else 1.05


func run_amount(t: float) -> float:
	return clampf(_hermite(SHAKE_KEYS, t, 2), 0.0, 1.0)


## Footstep count (a new one = a step).
func step_index(t: float) -> int:
	if t >= T_TRIP:
		return -1
	return int(dist(t) / 0.55) if run_amount(t) < 0.5 else 100000 + int(dist(t) / 1.05)


## His body on the floor at t (while he's on his feet): -Z is where he faces.
func body_xform(t: float) -> Transform3D:
	var tt := minf(t, T_TRIP)
	var s := body_s(tt)
	var f := path_frame(s)
	f.origin += f.basis.x * _hermite(LAT_KEYS, tt)
	f.basis = f.basis.rotated(Vector3.UP, deg_to_rad(_hermite(FACE_KEYS, tt)))
	return f


## The camera in his hand, on his feet: his body, the aim, the shake.
func hand_cam(t: float) -> Transform3D:
	var b := body_xform(t)
	var trem := _hermite(SHAKE_KEYS, t, 1)
	var run := run_amount(t)
	var d := dist(t)
	var ph := fposmod(d, 1.05) / 1.05 * TAU            # (one stride: two footfalls)
	var yaw := _hermite(CYAW_KEYS, t)
	var pitch := _hermite(CPITCH_KEYS, t)
	var roll := 0.0
	# The hand: a slow drift, a fast tremor (scared), and running, the whole
	# arm swinging with each stride.
	yaw += _wob(t * 0.9, 1.0) * trem + _wob(t * 7.3, 2.0) * trem * 0.35
	pitch += _wob(t * 0.8, 3.0) * trem * 0.8 + _wob(t * 8.1, 4.0) * trem * 0.3
	roll += _wob(t * 0.6, 5.0) * trem * 1.4
	yaw += sin(ph) * 6.0 * run
	pitch += sin(ph * 2.0) * 5.0 * run - absf(sin(ph)) * 3.0 * run
	roll += sin(ph + 0.6) * 9.0 * run + _wob(t * 3.1, 6.0) * 5.0 * run
	# Walking: a jolt down on each footfall.
	if run < 0.5:
		var w := fposmod(d, 0.55) / 0.55
		pitch -= exp(-w * 9.0) * 2.2 * clampf(speed(t) / 0.8, 0.0, 1.0)
	var h := _hermite(CH_KEYS, t) + absf(sin(ph)) * 0.06 * run
	var basis := b.basis * Basis.from_euler(Vector3(deg_to_rad(pitch), deg_to_rad(yaw), deg_to_rad(roll)))
	# Held out in front of his chest; looking back, it goes out over his
	# shoulder (the side he turned to).
	var back := smoothstep(40.0, 120.0, absf(yaw))
	var off := Vector3(0.05, h, -0.2).lerp(Vector3(0.36 * signf(yaw) * -1.0, h + 0.04, 0.02), back)
	var pos := b.origin + b.basis * off
	return Transform3D(basis, pos)


## The camera at t: in his hand, then (after he trips) flying, then on the floor.
func pose(t: float) -> Transform3D:
	if t < T_TRIP:
		return hand_cam(t)
	return fall_cam(t)


## The fall, keyed in the path's terms: [t, s, lat, h, yaw (0 = facing +s,
## + = left), pitch, roll]. The first key is where his hand had it as he
## tripped (worked out here), so it carries straight on: his foot catches
## (it jolts to a stop), it pitches down and rolls, flies out of his hand,
## tumbles, hits the floor (T_LAND), bounces once, settles on its side.
func _build_fall() -> void:
	var c0 := hand_cam(T_TRIP)
	var s0 := s_of(c0.origin)
	var fr := path_frame(s0)
	var lat0 := (c0.origin - fr.origin).dot(fr.basis.x)
	var e := (fr.basis.inverse() * c0.basis).get_euler()
	var y0 := rad_to_deg(e.y)
	var h0 := c0.origin.y
	_fall_keys = [
		[T_TRIP, s0, lat0, h0, y0, rad_to_deg(e.x), rad_to_deg(e.z)],
		[38.05, s0 + 0.45, lat0 + 0.03, h0 - 0.12, y0 + 3.0, -42.0, -14.0],
		[38.17, s0 + 0.85, lat0 + 0.06, h0 - 0.42, 12.0, -78.0, -32.0],
		[38.32, 61.55, 0.2, 0.72, 70.0, -118.0, -72.0],
		[38.45, 62.1, 0.26, 0.28, 128.0, -70.0, -98.0],
		[T_LAND, CAM_REST_S, 0.25, 0.1, 150.0, -12.0, -96.0],
		[38.68, CAM_REST_S + 0.05, 0.27, 0.19, 146.0, 6.0, -82.0],
		[38.82, CAM_REST_S + 0.01, 0.25, 0.1, 141.0, -3.0, -93.0],
		[39.0, CAM_REST_S, CAM_REST_LAT, CAM_REST_H, CAM_REST_YAW, 0.0, -90.0],
		[LENGTH + 1.0, CAM_REST_S, CAM_REST_LAT, CAM_REST_H, CAM_REST_YAW, 0.0, -90.0],
	]
	_cam_rest = fall_cam(LENGTH)
	# His hand reaches for it: the wrist on the floor ~0.42 m in front of the
	# lens (the fingers nearer).
	var view := cam_view_flat()
	_hand_floor = Vector3(_cam_rest.origin.x, 0.035, _cam_rest.origin.z) + view * 0.5
	# The torch: in his hand as he trips, then on the floor off to the side
	# of the camera's view (out of shot), its beam across in front of the lens:
	# his hand, where its hands come down, where its head comes (lit from the
	# side: half of it dark).
	var th := torch_hand(T_TRIP)
	_torch_from = Transform3D(th[1], th[0])
	var side := view.cross(Vector3.UP).normalized()
	var base := Vector3(_cam_rest.origin.x, 0.035, _cam_rest.origin.z)
	var tp := base + view * 0.15 + side * 0.62
	for sg in [1.0, -1.0, 0.6, -0.6]:
		var c: Vector3 = base + view * 0.15 + side * 0.62 * sg
		if is_free(c + Vector3.UP * 0.05 + side * 0.15) and is_free(c + Vector3.UP * 0.05 - side * 0.15):
			tp = c
			break
	var aim := base + view * 0.5 + Vector3.UP * 0.1
	_torch_floor = Transform3D(Basis.looking_at(aim - tp, Vector3.UP), tp)


## The camera's view on the floor, flat (unit, horizontal).
func cam_view_flat() -> Vector3:
	var v := -_cam_rest.basis.z
	v.y = 0.0
	return v.normalized()


func fall_cam(t: float) -> Transform3D:
	var k := _fall_keys
	var s := _hermite(k, t, 1)
	var fr := path_frame(s)
	var pos := fr.origin + fr.basis.x * _hermite(k, t, 2) + Vector3.UP * _hermite(k, t, 3)
	var e := Vector3(deg_to_rad(_hermite(k, t, 5)), deg_to_rad(_hermite(k, t, 4)), deg_to_rad(_hermite(k, t, 6)))
	# The floor jumps when its hands slam down by the lens.
	var j := 0.0
	for st in [T_SLAP_A, T_SLAP_B]:
		var d: float = t - st
		if d > 0.0 and d < 0.5:
			j += exp(-d * 14.0) * sin(d * 70.0)
	pos += Vector3.UP * j * 0.012
	e.z += j * 0.05
	return Transform3D(fr.basis * Basis.from_euler(e), pos)


## How far it's dragged him back (m): three yanks.
func drag(t: float) -> float:
	return 2.4 * (0.12 * smoothstep(T_DRAG, 40.25, t) + 0.38 * smoothstep(40.45, 40.85, t) + 0.5 * smoothstep(40.95, 41.3, t))


## Where his feet are once he's going down (a frame on the floor, -Z the way
## his head points).
func worker_feet(t: float) -> Transform3D:
	return path_frame(FEET_S - drag(t))


## His left wrist: from the torch's grip as he goes over, out along the floor
## for the camera, then dragged back with him.
func worker_hand(t: float) -> Vector3:
	var u := smoothstep(T_TRIP, 38.5, t)
	var p := _torch_from.origin.lerp(_hand_floor, u) + Vector3.UP * 0.25 * sin(PI * u)
	return p - path_dir(FEET_S) * drag(t)


## His ankle (k 0 = left) on the floor, for its hands.
func worker_ankle(k: int, t: float) -> Vector3:
	var f := worker_feet(t)
	return f.origin + f.basis.x * (-0.12 if k == 0 else 0.14) + Vector3.UP * 0.07


## The dropped torch: out of his hand, a flip through the air, on the floor.
func torch_drop_xform(t: float) -> Transform3D:
	if t >= T_TORCH_LAND:
		var d := t - T_TORCH_LAND
		var hop := 0.04 * exp(-d * 9.0) * absf(sin(d * 26.0))
		return Transform3D(_torch_floor.basis, _torch_floor.origin + Vector3.UP * hop)
	var u := clampf((t - T_TRIP) / (T_TORCH_LAND - T_TRIP), 0.0, 1.0)
	var q := _torch_from.basis.get_rotation_quaternion().slerp(_torch_floor.basis.get_rotation_quaternion(), u)
	var b := Basis(q) * Basis(Vector3.RIGHT, TAU * 2.0 * u)
	var p := _torch_from.origin.lerp(_torch_floor.origin, u) + Vector3.UP * 0.35 * sin(PI * u)
	return Transform3D(b, p)


## The torch's power: it flickers as it hits the floor. Then, in the silence,
## it dies: down to a dull glow as its head comes down, so all you see coming
## are its eyes. It stutters back on a few times, a few frames at a time (a
## piece of it each time: its teeth, a wet cheekbone, the jaw dropping), and
## dies again.
const TORCH_FLASHES := [[44.12, 0.1], [44.66, 0.05], [44.76, 0.13], [45.28, 0.24], [45.8, 0.07]]
func torch_power(t: float) -> float:
	if t >= 43.35:
		var hash_ := fposmod(sin(floor(t * 30.0) * 78.233) * 43758.5453, 1.0)
		var p := lerpf(1.0, 0.04, smoothstep(43.35, 43.75, t)) * (0.35 if t < 43.75 and hash_ < 0.35 else 1.0)
		for fl in TORCH_FLASHES:
			if t >= float(fl[0]) and t < float(fl[0]) + float(fl[1]):
				p = 0.55 if hash_ < 0.3 else 1.0
		return p
	if t < T_TORCH_LAND or t > 38.95:
		return 1.0
	var f := fposmod(sin(floor(t * 30.0) * 12.9898) * 43758.5453, 1.0)
	return 0.12 if f < 0.45 else 1.0


## The Thing's scripted moments after he falls ({} before): its hands on his
## ankles (it drags him), then slammed down by the lens; it crouches; its head
## comes down into the lens and turns on its side to match the camera's.
func thing_script(t: float) -> Dictionary:
	if t < 38.2:
		return {}
	var view := cam_view_flat()
	var side := view.cross(Vector3.UP).normalized()
	var base := Vector3(_cam_rest.origin.x, 0.0, _cam_rest.origin.z)
	# (A right by the lens, cut by the frame's edge; B further in, across.)
	var slam_a := base + view * 0.3 + side * 0.16
	var slam_b := base + view * 0.9 - side * 0.25
	# (which of its arms lands where: its left (arm 0) the one more to its left)
	var fr := path_frame(61.5)
	var a_left := (slam_a - fr.origin).dot(fr.basis.x) < (slam_b - fr.origin).dot(fr.basis.x)
	var hands := []
	for k in 2:
		var to: Vector3 = slam_a if (k == 0) == a_left else slam_b
		var t_hit := T_SLAP_A if (k == 0) == a_left else T_SLAP_B
		var t_go := t_hit - 0.42
		var p: Vector3
		if t < t_go:
			p = worker_ankle(k, t)
		else:
			var from := worker_ankle(k, t_go)
			var w := clampf((t - t_go) / (t_hit - t_go), 0.0, 1.0)
			p = from.lerp(to, smoothstep(0.0, 1.0, w)) + Vector3.UP * 0.8 * sin(PI * pow(w, 0.7))
		hands.append([p, Vector3.UP, smoothstep(38.2, 38.7, t), t >= t_hit or t < t_go])
	var out := {"hands": hands, "crouch": smoothstep(41.5, 43.3, t)}
	if t >= T_HEAD:
		# (right in the lens, his face filling the frame: his eyes a little
		# under the middle of it, so his mouth (over them: he's upside down)
		# is in it too, dropping open)
		var fin := _cam_rest.origin - _cam_rest.basis.z * 0.36 - _cam_rest.basis.y * 0.035
		fin.y = maxf(fin.y, 0.13)
		fin += Vector3(sin(t * 1.7) * 0.004, sin(t * 2.3) * 0.003, 0.0) * smoothstep(T_HEAD_IN, 45.0, t)
		out["head"] = {"mid": fin + Vector3.UP * 0.5 + view * 0.05, "final": fin,
				"u1": smoothstep(T_HEAD, 44.05, t), "u2": smoothstep(44.0, T_HEAD_IN, t),
				"axis": -_cam_rest.basis.y, "turn": smoothstep(43.85, T_HEAD_IN, t),
				"tilt": deg_to_rad(-19.0) * smoothstep(44.8, 45.95, t)}
	return out


## The door: open flat to the wall, slammed at T_SLAM, bursts at T_BURST.
func door_angle(t: float) -> float:
	if t < 29.7:
		return -88.0
	if t < T_SLAM:
		var u := (t - 29.7) / (T_SLAM - 29.7)
		return lerpf(-88.0, 0.0, u * u)
	if t < T_BURST:
		# (shut; it shudders; then it hits it from the far side)
		var th := 0.0
		if t > T_THUD:
			th = -7.0 * exp(-(t - T_THUD) * 9.0) * absf(sin((t - T_THUD) * 30.0))
		return 2.0 * exp(-(t - T_SLAM) * 9.0) * cos((t - T_SLAM) * 40.0) + th
	var b := (t - T_BURST) / 0.14
	if b < 1.0:
		return lerpf(0.0, -93.0, b * b)
	return -93.0 + 12.0 * exp(-(t - T_BURST - 0.14) * 6.0) * absf(sin((t - T_BURST) * 18.0))


## The torch hand at t (on his feet): [wrist, basis], from the camera. Running,
## it flails with every stride; scared still, it shakes.
func torch_hand(t: float) -> Array:
	var c := pose(t)
	var wrist := Vector3(_hermite(TORCH_KEYS, t, 1), _hermite(TORCH_KEYS, t, 2), _hermite(TORCH_KEYS, t, 3))
	var ayaw := _hermite(TORCH_KEYS, t, 4)
	var apitch := _hermite(TORCH_KEYS, t, 5)
	var run := run_amount(t)
	var trem := _hermite(SHAKE_KEYS, t, 1)
	var ph := step_phase(t)
	wrist += Vector3(sin(ph) * 0.09, cos(ph * 2.0) * 0.05 - 0.02, sin(ph + 0.6) * 0.1) * run
	ayaw += sin(ph + 1.0) * 24.0 * run + _wob(t * 2.3, 7.0) * 14.0 * run + _wob(t * 8.7, 8.0) * trem * 0.5
	apitch += sin(ph * 2.0 + 0.4) * 16.0 * run + _wob(t * 2.9, 9.0) * 10.0 * run + _wob(t * 9.4, 10.0) * trem * 0.5
	var b := c.basis * Basis.from_euler(Vector3(deg_to_rad(apitch), deg_to_rad(ayaw), 0.0))
	return [c * wrist, b]


## Where the light is at t.
func torch_xform(t: float) -> Transform3D:
	var th := torch_hand(t)
	return Transform3D(th[1], th[0] + (th[1] as Basis) * TapeFilmer.TORCH_TIP)


# ===================================================================== play

## The auto-focus: never quite sharp (it's VHS), and now and then it hunts.
func focus(t: float) -> float:
	var f := 0.1 + 0.05 * (0.5 + 0.5 * sin(t * 0.9))
	for h in [[12.5, 1.2, 0.6], [18.1, 0.9, 0.5], [38.6, 1.2, 0.7], [44.4, 0.9, 0.65], [45.2, 0.7, 0.4]]:
		var u: float = (t - h[0]) / h[1]
		if u > 0.0 and u < 1.0:
			f = maxf(f, h[2] * sin(u * PI) * (0.55 + 0.45 * sin((t - h[0]) * 13.0)))
	return clampf(f, 0.0, 1.0)


func glitch(t: float) -> float:
	var g := 0.0
	for x in [[0.0, 0.55, 1.0], [T_LAND, 0.35, 1.0], [T_SLAM, 0.12, 0.45], [T_BURST, 0.1, 0.3]]:
		var u: float = absf(t - x[0]) / x[1]
		if u < 1.0:
			g = maxf(g, x[2] * (1.0 - u))
	return g


## The tape breaking up (0..1): while he runs, worse the harder the camera
## swings (tracking errors, lines tearing, the picture hopping); spikes at the
## door, the burst, the trip, the fall, its hands; steady in the silence.
func tracking(t: float) -> float:
	var a := pose(t - 0.03).basis.z.angle_to(pose(t + 0.03).basis.z) / 0.06
	var run := run_amount(t) if t < T_TRIP else 0.0
	var tr := 0.06 + run * 0.28 + clampf(a / 14.0, 0.0, 0.45)
	# (the burst: a jolt, not a wipe-out, you have to SEE it come through)
	for x in [[T_SLAM, 0.25, 0.5], [T_THUD, 0.2, 0.35], [T_BURST, 0.3, 0.45], [T_TRIP, 0.65, 0.9],
			[T_LAND, 0.8, 1.0], [T_SLAP_A, 0.4, 0.7], [T_SLAP_B, 0.4, 0.7], [T_HEAD_IN, 0.3, 0.3]]:
		var d: float = t - float(x[0])
		if d >= 0.0 and d < float(x[1]):
			tr = maxf(tr, float(x[2]) * (1.0 - d / float(x[1])))
	if t >= SILENT_FROM and t < T_HEAD_IN:
		tr = minf(tr, 0.03)
	return clampf(tr, 0.0, 1.0)


## White dropout streaks (0..1): with the tracking.
func dropout(t: float) -> float:
	return clampf(tracking(t) * 0.9 - 0.05, 0.0, 1.0)


## The auto-exposure (a gain on the picture: > 1 brighter and noisier). On his
## feet it pumps after the torch: pointed at a wall close by, it stops down;
## into the dark, it opens up, lagging (averaged over the last ~0.6 s). On the
## floor it hunts. When the torch dies it opens right up (grain), and it's
## too slow for the torch's stutters: they blow out.
const GAIN_KEYS := [
	[T_TRIP, 1.1], [T_LAND, 0.8], [39.2, 1.3], [40.0, 1.35], [41.3, 1.5], [41.95, 1.0], [42.4, 1.25],
	[43.0, 1.45], [43.5, 1.5], [44.1, 1.85], [45.0, 1.95], [LENGTH, 1.95],
]


func _ae_target(t: float) -> float:
	var tx := torch_xform(t)
	var hit := surface_hit(tx.origin, -tx.basis.z, 6.0)
	var d := (hit[0] as Vector3).distance_to(tx.origin)
	return clampf(pow(maxf(d, 0.01) / 2.0, 0.6), 0.75, 1.55)


func gain(t: float) -> float:
	if t >= T_TRIP:
		return _hermite(GAIN_KEYS, t)
	var acc := 0.0
	var wsum := 0.0
	for i in 6:
		var w := exp(-float(i) * 0.5)
		acc += _ae_target(maxf(t - i * 0.12, 0.0)) * w
		wsum += w
	return acc / wsum


func blue(t: float) -> float:
	return 1.0 if t >= BLUE_AT else 0.0


func apply(t: float) -> void:
	var c := pose(t)
	cam.global_transform = c
	door_pivot.rotation_degrees.y = door_angle(t)
	if t < T_TRIP:
		var th := torch_hand(t)
		var walk := clampf(speed(t) / 0.45, 0.0, 1.0)
		filmer.pose_standing(body_xform(t), c, th[0], th[1], step_phase(t), run_amount(t), walk)
	else:
		filmer.pose_fallen(worker_feet(t), smoothstep(T_TRIP, 38.5, t), worker_hand(t),
				smoothstep(T_DRAG - 0.1, T_DRAG + 0.1, t) * (1.0 - smoothstep(41.2, 41.5, t)), t)
		filmer.drop_torch(torch_drop_xform(t))
	torch.global_transform = filmer.torch_tip_xform()
	var pw := torch_power(t)
	light.light_energy = LIGHT_E * pw
	# (on the floor, its spill is mostly into the floor: a little only)
	fill.light_energy = FILL_E * pw * (0.25 if t >= T_TORCH_LAND else 1.0)
	thing.pose_at(t, c, thing_script(t))


## Which beat it's in (F3, the tests).
func beat(t: float) -> String:
	if t >= BLUE_AT:
		return "blue"
	if t >= SILENT_FROM:
		if t >= 43.35:
			return "f: the torch dies, the head" if t >= SILENT_TO else "f: silence, the torch dies"
		return "f: silence"
	if t >= T_TRIP:
		if t >= T_DRAG - 0.2 and t < 41.3:
			return "e: his hand dragged out"
		if t >= 41.3:
			return "e: its limbs past the lens"
		return "e: he trips" if t < T_LAND else "e: the camera on its side"
	if t >= T_RUN:
		if t >= 23.3 and t < 24.45:
			return "d: the chase, look back 1"
		if t >= 27.0 and t < 28.05:
			return "d: the chase, look back 2"
		if t >= 29.45 and t < 31.2:
			return "d: the chase, the door"
		if t >= 34.5 and t < 35.6:
			return "d: the chase, look back 3"
		return "d: the chase"
	if t >= T_LURCH:
		return "c: it moves"
	if t >= T_TAPS:
		return "b: taps ahead"
	return "a: nervous walking"

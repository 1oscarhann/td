class_name TapeThing
extends Node3D
## THE TAPE: the Thing. A real 3D creature: a low-poly skinned mesh on a
## Skeleton3D, all built in code (no .glb), PS1 style (vertices snapped to a
## coarse screen grid, its skin a 64 px nearest-filtered texture) and wet (a
## hard banded highlight wherever the torch catches it: thing3d.gdshader).
## Its colours are the game's own Thing's (scenes/creatures/wedged_thing.gd).
##
## It's too big for the corridor. It goes along the ceiling, its back scraping
## it, WEDGED in by eight long limbs braced against both walls, the ceiling and
## the floor; one tall narrow head with one eye hangs low on a long neck,
## locked on the camera. It crawls by moving its limbs alternately: two groups
## of four, each limb's hand or spike planting where a ray from its body meets
## a wall, two-bone IK doing the rest. Still, every limb is planted and only
## its head moves. Chasing, the limbs slap down in a fast rhythm.
##
## Everything is a pure function of tape time (pose_at): a plant is worked out
## from its step number, never from the last frame, so it seeks anywhere.

const SKIN := Color(0.30, 0.29, 0.29)
const SKIN_BACK := Color(0.17, 0.17, 0.18)
const SKIN_LIT := Color(0.42, 0.40, 0.39)
const RIM := Color(0.58, 0.55, 0.51)
const BONE := Color(0.74, 0.70, 0.63)
const GUT := Color(0.42, 0.24, 0.23)
const EYE_WHITE := Color(0.93, 0.87, 0.70)
const PUPIL := Color(0.02, 0.02, 0.02)

## The bones. Limb k is 6 + 3k (upper), +1 (lower), +2 (its hand or spike).
const B_PELVIS := 0
const B_ABDOMEN := 1
const B_CHEST := 2
const B_NECK0 := 3
const B_NECK1 := 4
const B_HEAD := 5
const B_LIMB0 := 6
const N_LIMBS := 8
## The spine's joints: s offsets from the chest (+ = the way it faces), and
## their heights (its back right up under the ceiling).
## It's big: its body over a metre wide and nearly a metre deep, filling the
## top of the corridor, its back up against the ceiling.
const SPINE_O := [-1.2, -0.6, 0.0, 0.55]
const SPINE_Y := [1.85, 1.86, 1.78, 1.55]
const NECK_LEN := 0.5
const HEAD_LEN := 0.68
## The eye on the head (along its long axis, out of its face).
const EYE_V := 0.28
const EYE_Z := 0.11
## The limbs, in left/right pairs (k even = left): which bone they hang from,
## where (side, up, s offset from the chest), which way they reach for a wall
## (out, up, forward), where the knee or elbow points (out, up, forward), the
## bone lengths and radii, and whether it ends in a hand (else a spike).
const LIMBS := [
	# 0/1 the arms: from under the chest, forward and down to the walls ahead, hands flat on them
	{"root": B_CHEST, "at": Vector3(0.4, -0.12, 0.3), "dir": Vector3(0.45, -0.45, 0.9), "pole": Vector3(0.6, 0.6, -0.2),
		"len": [1.0, 1.0, 0.38], "r": [0.09, 0.065, 0.045], "hand": true},
	# 2/3 forward and up into the top corners, ahead (the knees out and down)
	{"root": B_CHEST, "at": Vector3(0.38, 0.22, 0.0), "dir": Vector3(0.35, 0.2, 0.95), "pole": Vector3(0.7, -0.6, 0.1),
		"len": [0.95, 0.95, 0.26], "r": [0.08, 0.058, 0.035], "hand": false},
	# 4/5 out and back to the walls (the knees up by the ceiling: a spider's)
	{"root": B_ABDOMEN, "at": Vector3(0.36, -0.05, -0.55), "dir": Vector3(0.4, -0.3, -0.9), "pole": Vector3(0.4, 1.0, 0.0),
		"len": [0.9, 0.95, 0.26], "r": [0.08, 0.058, 0.035], "hand": false},
	# 6/7 down and back to where the floor meets the walls (the longest)
	{"root": B_PELVIS, "at": Vector3(0.36, -0.2, -1.1), "dir": Vector3(0.3, -1.0, -0.55), "pole": Vector3(0.75, 0.8, 0.1),
		"len": [1.2, 1.25, 0.3], "r": [0.085, 0.06, 0.04], "hand": false},
]
## The gait: one stride (m of the body), the part of it each limb is in the air,
## and when in the stride each limb lifts: two groups of four, A {0, 3, 4, 7}
## and B {1, 2, 5, 6}, half a stride apart, a little staggered inside a group
## (so a group lands as a quick ta-ta-ta-tap, not one thud).
const STRIDE := 1.3
const DUTY := 0.3
const PHASE := [0.0, 0.5, 0.54, 0.04, 0.08, 0.58, 0.62, 0.12]

## Where its chest is along the path (m), over the tape. Still at the edge of
## the fog; the lurch at 18; the chase; held behind the door, the thud, the
## burst; at his heels when he trips.
const S_STILL := 5.6
const KEYS := [
	[0.0, S_STILL], [18.0, S_STILL], [18.2, 5.9], [18.55, 7.4], [18.95, 8.7], [19.25, 9.1], [19.6, 9.25],
	[20.3, 10.8], [21.2, 12.9], [22.4, 15.4], [23.8, 17.7], [25.0, 21.2], [26.3, 25.8], [27.5, 30.3],
	[28.7, 33.6], [29.88, 36.3], [30.1, 37.0], [30.25, 37.25], [30.55, 37.05], [30.85, 37.4], [31.0, 38.1],
	[31.15, 38.5], [31.6, 38.95], [32.0, 39.6], [32.5, 41.0], [33.5, 44.5], [35.0, 49.6], [36.4, 53.7],
	# (he's down: it's on him, drags him back, then comes on over the camera)
	[37.9, 58.0], [38.3, 59.1], [38.7, 59.7], [40.0, 59.8], [41.3, 57.4], [41.4, 57.45], [41.85, 60.5],
	[42.25, 61.3], [42.6, 61.5], [60.0, 61.5],
]
## How low it gets, crouched over the camera (m off its spine at full crouch).
const CROUCH := 0.6
## When the head jerks (still: a quick tilt, then it settles).
const TWITCH := [13.25, 14.9, 16.75]

var world = null                    # the TapeWorld
var skel: Skeleton3D
var body: MeshInstance3D
var rest_glob: Array[Transform3D] = []
var pose_glob: Array[Transform3D] = []
var parent_of: Array[int] = []
## After pose_at: where its eye is, and which limbs are planted.
var eye_pos := Vector3.ZERO
var planted: Array[bool] = []

var _g0 := 0.0                      # where the stride count starts (still = every limb down)
var _plants := {}                   # (limb, step) -> [point, normal]
var _root_local: Array[Vector3] = []   # each limb's root, in its spine bone's space


func build(w) -> void:
	world = w
	name = "Thing"
	# (Every limb on the ground in the still pose: the stride's 5% in.)
	_g0 = S_STILL - 0.05 * STRIDE
	planted.resize(N_LIMBS)
	_build_skeleton()
	_build_mesh()


# ================================================================ the skeleton

static func _bb(y: Vector3, hint: Vector3) -> Basis:
	var yy := y.normalized()
	var x := hint - yy * hint.dot(yy)
	if x.length() < 0.001:
		x = Vector3.UP.cross(yy) if absf(yy.y) < 0.9 else Vector3.RIGHT
	x = x.normalized()
	return Basis(x, yy, x.cross(yy))


func _side(k: int) -> float:
	return -1.0 if k % 2 == 0 else 1.0


func _build_skeleton() -> void:
	skel = Skeleton3D.new()
	skel.name = "Skeleton"
	add_child(skel)
	var names := ["pelvis", "abdomen", "chest", "neck0", "neck1", "head"]
	var parents := [-1, B_PELVIS, B_ABDOMEN, B_CHEST, B_NECK0, B_NECK1]
	# The rest pose: straight along -Z at 2 m, the limbs straight out sideways.
	var spine_b := Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
	var origins := [Vector3(0, 2, 1.2), Vector3(0, 2, 0.6), Vector3(0, 2, 0), Vector3(0, 2, -0.55),
			Vector3(0, 2, -0.55 - NECK_LEN), Vector3(0, 2, -0.55 - NECK_LEN * 2.0)]
	for i in 6:
		rest_glob.append(Transform3D(spine_b, origins[i]))
	for k in N_LIMBS:
		var lim: Dictionary = LIMBS[k >> 1]
		var sd := _side(k)
		var at: Vector3 = lim.at
		var root := Vector3(at.x * sd, 2.0 + at.y, -at.z)
		var y := Vector3(sd, 0, 0)
		var b := Basis(Vector3.FORWARD, y, Vector3.FORWARD.cross(y))
		var lens: Array = lim.len
		rest_glob.append(Transform3D(b, root))
		rest_glob.append(Transform3D(b, root + y * float(lens[0])))
		rest_glob.append(Transform3D(b, root + y * (float(lens[0]) + float(lens[1]))))
		var side_n := "L" if sd < 0 else "R"
		names.append_array(["limb%d%s_upper" % [k >> 1, side_n], "limb%d%s_lower" % [k >> 1, side_n],
				("hand%s" % side_n) if lim.hand else ("limb%d%s_spike" % [k >> 1, side_n])])
		var rb: int = lim.root
		parents.append_array([rb, B_LIMB0 + k * 3, B_LIMB0 + k * 3 + 1])
	for i in names.size():
		skel.add_bone(names[i])
	for i in names.size():
		parent_of.append(parents[i])
		if parents[i] >= 0:
			skel.set_bone_parent(i, parents[i])
		var p: Transform3D = Transform3D.IDENTITY if parents[i] < 0 else rest_glob[parents[i]]
		skel.set_bone_rest(i, p.affine_inverse() * rest_glob[i])
	skel.reset_bone_poses()
	pose_glob = rest_glob.duplicate()
	for k in N_LIMBS:
		var lim: Dictionary = LIMBS[k >> 1]
		var rb: int = lim.root
		_root_local.append(rest_glob[rb].affine_inverse() * rest_glob[B_LIMB0 + k * 3].origin)


# ==================================================================== the mesh

## A mesh being built: one surface's arrays (four bone weights a vertex).
class Buf:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var b := PackedInt32Array()
	var w := PackedFloat32Array()
	var i := PackedInt32Array()

	func vert(p: Vector3, nn: Vector3, t: Vector2, col: Color, bones: Array, weights: Array) -> int:
		v.append(p)
		n.append(nn)
		uv.append(t)
		c.append(col)
		for k in 4:
			b.append(int(bones[k]) if k < bones.size() else 0)
			w.append(float(weights[k]) if k < weights.size() else 0.0)
		return v.size() - 1

	## A triangle, wound clockwise seen from outside (Godot's front face).
	func tri(a: int, bb: int, cc: int) -> void:
		var cr := (v[bb] - v[a]).cross(v[cc] - v[a])
		if cr.dot(n[a] + n[bb] + n[cc]) > 0.0:
			i.append_array([a, cc, bb])
		else:
			i.append_array([a, bb, cc])

	func arrays() -> Array:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_BONES] = b
		arr[Mesh.ARRAY_WEIGHTS] = w
		arr[Mesh.ARRAY_INDEX] = i
		return arr


## A tube along a frame's +Y (model space, the rest pose): rings
## [v, rx, rz, ridge, colour], `sides` round, the first vertex of each ring on
## the frame's +Z (pushed out by `ridge`: the spine's knobs). Its first ring is
## shared half and half with bone `first`, its last with `last` (the joints
## bend smoothly). Skin (textured, `col` a multiplier, the top darker by
## `dark_top`) or solid (`col` the colour, the white texture).
func _tube(buf: Buf, bone: int, xf: Transform3D, rings: Array, sides: int, first := -1, last := -1, solid := false, dark_top := 0.0) -> void:
	var base := buf.v.size()
	var nr := rings.size()
	for ri in nr:
		var r: Array = rings[ri]
		var vv: float = r[0]
		var bones := [bone]
		var weights := [1.0]
		if ri == 0 and first >= 0:
			bones = [bone, first]
			weights = [0.5, 0.5]
		elif ri == nr - 1 and last >= 0:
			bones = [bone, last]
			weights = [0.5, 0.5]
		var ridge: float = r[3] if r.size() > 3 else 1.0
		for si in sides + 1:
			var th := PI * 0.5 + TAU * float(si) / sides
			var k := ridge if si % sides == 0 else 1.0
			var rx: float = float(r[1]) * k
			var rz: float = float(r[2]) * k
			var lp := Vector3(cos(th) * rx, vv, sin(th) * rz)
			var ln := Vector3(cos(th) / maxf(float(r[1]), 0.001), 0.0, sin(th) / maxf(float(r[2]), 0.001)).normalized()
			var col := Color.WHITE
			var t2 := Vector2(float(si) / sides, vv * 1.1)
			if solid:
				col = r[4] if r.size() > 4 else SKIN
				t2 = Vector2(0.5, 0.5)
			else:
				var m := lerpf(1.0, 0.55, clampf(sin(th), 0.0, 1.0) * dark_top)
				col = Color(m, m, m)
				if r.size() > 4:
					col = r[4]
			buf.vert(xf * lp, (xf.basis * ln).normalized(), t2, col, bones, weights)
	for ri in nr - 1:
		for si in sides:
			var a := base + ri * (sides + 1) + si
			var c2 := a + sides + 1
			buf.tri(a, a + 1, c2 + 1)
			buf.tri(a, c2 + 1, c2)


## An ellipsoid (solid colour), centred at `c` in frame `xf`.
func _blob(buf: Buf, bone: int, xf: Transform3D, c: Vector3, rad: Vector3, col: Color, lat := 4, lon := 6) -> void:
	var base := buf.v.size()
	for a in lat + 1:
		var phi := PI * float(a) / lat
		for o in lon + 1:
			var th := TAU * float(o) / lon
			var u := Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
			var nn := Vector3(u.x / rad.x, u.y / rad.y, u.z / rad.z).normalized()
			buf.vert(xf * (c + u * rad), (xf.basis * nn).normalized(), Vector2(0.5, 0.5), col, [bone], [1.0])
	for a in lat:
		for o in lon:
			var i0 := base + a * (lon + 1) + o
			var i2 := i0 + lon + 1
			buf.tri(i0, i0 + 1, i2 + 1)
			buf.tri(i0, i2 + 1, i2)


## A box (solid colour) in frame `xf`.
func _cube(buf: Buf, bone: int, xf: Transform3D, c: Vector3, size: Vector3, col: Color) -> void:
	var h := size * 0.5
	for ax in 3:
		for sg in [-1.0, 1.0]:
			var nrm := Vector3.ZERO
			nrm[ax] = sg
			var u := Vector3.ZERO
			u[(ax + 1) % 3] = 1.0
			var v := Vector3.ZERO
			v[(ax + 2) % 3] = 1.0
			var base := buf.v.size()
			for q in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var p := c + nrm * h + u * h * float(q[0]) + v * h * float(q[1])
				buf.vert(xf * p, (xf.basis * nrm).normalized(), Vector2(0.5, 0.5), col, [bone], [1.0])
			buf.tri(base, base + 1, base + 2)
			buf.tri(base, base + 2, base + 3)


## Its skin: 64 px, mottled (darker blotches, paler wet patches), with veins.
func _skin_texture() -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var g := []
	for j in 9:
		var row := []
		for i in 9:
			row.append(rng.randf())
		g.append(row)
	for y in 64:
		for x in 64:
			var fx := x / 8.0
			var fy := y / 8.0
			var ix := int(fx)
			var iy := int(fy)
			var tx := fx - ix
			var ty := fy - iy
			var a: float = lerpf(g[iy][ix % 8], g[iy][(ix + 1) % 8], tx)
			var b: float = lerpf(g[(iy + 1) % 8][ix % 8], g[(iy + 1) % 8][(ix + 1) % 8], tx)
			var nv := lerpf(a, b, ty) + rng.randf_range(-0.12, 0.12)
			var col := SKIN
			if nv < 0.35:
				col = SKIN.lerp(SKIN_BACK, clampf((0.35 - nv) * 3.0, 0.0, 1.0))
			elif nv > 0.68:
				col = SKIN.lerp(SKIN_LIT, clampf((nv - 0.68) * 3.0, 0.0, 1.0))
			img.set_pixel(x, y, col)
	# Veins: a few wandering dark-red threads.
	for vein in 7:
		var p := Vector2(rng.randf() * 64.0, rng.randf() * 64.0)
		var d := Vector2.from_angle(rng.randf() * TAU)
		for step in 40:
			var px := int(fposmod(p.x, 64.0))
			var py := int(fposmod(p.y, 64.0))
			img.set_pixel(px, py, img.get_pixel(px, py).lerp(GUT * 0.7, 0.55))
			d = d.rotated(rng.randf_range(-0.5, 0.5))
			p += d
	return ImageTexture.create_from_image(img)


func _material(tex: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://scenes/tape/thing3d.gdshader")
	m.set_shader_parameter("albedo_tex", tex)
	return m


func _build_mesh() -> void:
	var sk := Buf.new()             # the skin (textured)
	var so := Buf.new()             # the eye, the teeth, the claws, the fingers
	var R := rest_glob
	# The spine: a huge hunched, ribbed body (the knobs of its spine along the
	# top), a thick neck.
	_tube(sk, B_PELVIS, R[B_PELVIS], [[-0.42, 0.0, 0.0], [-0.36, 0.2, 0.2, 1.1], [-0.2, 0.36, 0.38, 1.15],
			[0.0, 0.43, 0.46, 1.18], [0.2, 0.42, 0.44, 1.1], [0.42, 0.36, 0.38, 1.15], [0.6, 0.33, 0.35, 1.08]],
			9, -1, B_ABDOMEN, false, 1.0)
	_tube(sk, B_ABDOMEN, R[B_ABDOMEN], [[0.0, 0.33, 0.35, 1.08], [0.12, 0.31, 0.33, 1.15], [0.24, 0.32, 0.34, 1.05],
			[0.36, 0.36, 0.37, 1.15], [0.48, 0.43, 0.42, 1.05], [0.6, 0.47, 0.45, 1.12]], 9, B_PELVIS, B_CHEST, false, 1.0)
	_tube(sk, B_CHEST, R[B_CHEST], [[0.0, 0.47, 0.45, 1.12], [0.07, 0.53, 0.48, 1.04], [0.13, 0.48, 0.45, 1.12],
			[0.2, 0.54, 0.49, 1.04], [0.27, 0.49, 0.45, 1.12], [0.34, 0.52, 0.46, 1.04], [0.42, 0.42, 0.38, 1.1],
			[0.5, 0.25, 0.22], [0.55, 0.12, 0.12]], 9, B_ABDOMEN, B_NECK0, false, 1.0)
	_tube(sk, B_NECK0, R[B_NECK0], [[0.0, 0.12, 0.12], [0.1, 0.1, 0.105, 1.2], [0.22, 0.09, 0.095],
			[0.34, 0.085, 0.09, 1.2], [0.5, 0.08, 0.085, 1.1]], 6, B_CHEST, B_NECK1, false, 0.8)
	_tube(sk, B_NECK1, R[B_NECK1], [[0.0, 0.08, 0.085, 1.1], [0.14, 0.077, 0.08], [0.28, 0.075, 0.078, 1.15],
			[0.5, 0.072, 0.072]], 6, B_NECK0, B_HEAD, false, 0.8)
	# The head: tall and narrow, hanging (its long axis +Y, crown to chin; its
	# face -Z), a crest down the back.
	var hx: Transform3D = R[B_HEAD]
	_tube(sk, B_HEAD, hx, [[0.0, 0.072, 0.072], [0.05, 0.12, 0.14, 1.25], [0.14, 0.135, 0.16, 1.2],
			[0.27, 0.13, 0.155, 1.15], [0.38, 0.1, 0.125, 1.1], [0.47, 0.095, 0.115], [0.56, 0.1, 0.11],
			[0.63, 0.08, 0.085], [0.68, 0.035, 0.04], [0.7, 0.0, 0.0]], 7, B_NECK1, -1, false, 0.6)
	# One eye, big, yellowed, a slit pupil. A mouth: a dark slit, teeth.
	_blob(so, B_HEAD, hx, Vector3(0, EYE_V, -EYE_Z), Vector3(0.08, 0.08, 0.08), EYE_WHITE, 5, 8)
	_blob(so, B_HEAD, hx, Vector3(0, EYE_V, -EYE_Z - 0.07), Vector3(0.046, 0.046, 0.015), GUT * 0.55, 3, 6)
	_blob(so, B_HEAD, hx, Vector3(0, EYE_V, -EYE_Z - 0.078), Vector3(0.014, 0.038, 0.012), PUPIL, 3, 6)
	# (a wide wet gash, a few crooked teeth, top and bottom: not a neat row)
	# (alpha: how wet; the gash glistens a little, it doesn't flare)
	var gash := GUT * 0.18
	gash.a = 0.35
	var inner := GUT * 0.55
	inner.a = 0.5
	_blob(so, B_HEAD, hx, Vector3(0, 0.525, -0.098), Vector3(0.085, 0.02, 0.03), gash, 3, 8)
	_blob(so, B_HEAD, hx, Vector3(0.008, 0.527, -0.104), Vector3(0.055, 0.01, 0.028), inner, 3, 6)
	# A heavy brow over the eye.
	var brow := SKIN_BACK
	brow.a = 0.6
	_blob(so, B_HEAD, hx, Vector3(0, EYE_V - 0.088, -0.112), Vector3(0.105, 0.028, 0.05), brow, 3, 8)
	for th in [[-0.05, 0.508, 0.028, 0.0], [-0.012, 0.508, 0.022, 0.2], [0.04, 0.508, 0.031, -0.15],
			[-0.03, 0.544, 0.02, PI], [0.022, 0.544, 0.026, PI + 0.25], [0.06, 0.542, 0.016, PI - 0.2]]:
		_tube(so, B_HEAD, hx * Transform3D(Basis(Vector3.BACK, float(th[3])), Vector3(float(th[0]), float(th[1]), -0.118)),
				[[0.0, 0.008, 0.007, 1.0, Color(BONE * 0.75, 0.6)], [float(th[2]), 0.0, 0.0, 1.0, Color(BONE * 0.6, 0.6)]], 3, -1, -1, true)
	# The limbs.
	for k in N_LIMBS:
		var lim: Dictionary = LIMBS[k >> 1]
		var lens: Array = lim.len
		var rr: Array = lim.r
		var bu := B_LIMB0 + k * 3
		var l1: float = lens[0]
		var l2: float = lens[1]
		var lt: float = lens[2]
		var r0: float = rr[0]
		var rk: float = rr[1]
		var rw: float = rr[2]
		_tube(sk, bu, R[bu], [[0.0, r0, r0], [0.08, r0 * 1.05, r0 * 1.05], [l1 * 0.5, r0 * 0.78, r0 * 0.78],
				[l1 - 0.07, rk * 1.18, rk * 1.18], [l1, rk, rk]], 5, int(lim.root), bu + 1)
		_tube(sk, bu + 1, R[bu + 1], [[0.0, rk, rk], [0.07, rk * 1.18, rk * 1.18], [l2 * 0.55, rk * 0.8, rk * 0.8],
				[l2, rw, rw]], 5, bu, bu + 2)
		if lim.hand:
			# A long hand: the palm, four long fingers curling into the wall,
			# claws (its local Z is the back of the hand).
			var hr: Transform3D = R[bu + 2]
			_tube(sk, bu + 2, hr, [[0.0, rw, rw], [0.06, rw * 1.6, rw * 0.75], [0.12, rw * 1.75, rw * 0.6]], 5, bu + 1)
			var fx := [-0.05, -0.017, 0.017, 0.05]
			var fl := [0.3, 0.36, 0.37, 0.31]
			var fa := [0.38, 0.13, -0.13, -0.38]
			for f in 4:
				var L: float = fl[f]
				var x1 := hr * Transform3D(Basis(Vector3.BACK, float(fa[f])), Vector3(float(fx[f]), 0.11, 0.0))
				_tube(so, bu + 2, x1, [[0.0, 0.018, 0.015, 1.0, SKIN], [L * 0.6, 0.015, 0.012, 1.0, SKIN]], 4, -1, -1, true)
				var x2 := x1 * Transform3D(Basis(Vector3.RIGHT, -0.55), Vector3(0, L * 0.6, 0))
				_tube(so, bu + 2, x2, [[0.0, 0.015, 0.012, 1.0, SKIN], [L * 0.28, 0.011, 0.009, 1.0, SKIN_BACK],
						[L * 0.42, 0.0, 0.0, 1.0, BONE]], 4, -1, -1, true)
		else:
			# A spike: the leg narrowing to a point of bare bone.
			_tube(so, bu + 2, R[bu + 2], [[0.0, rw, rw, 1.0, SKIN], [lt * 0.35, rw * 0.85, rw * 0.85, 1.0, SKIN_BACK],
					[lt * 0.75, rw * 0.45, rw * 0.45, 1.0, BONE * 0.8], [lt, 0.0, 0.0, 1.0, BONE]], 4, bu + 1, -1, true)
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sk.arrays())
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, so.arrays())
	# (Darker than the palette's flat SKIN: under a warm torch that grey reads
	# pale. Down here it's nearly black till the light's right on it.)
	var skin_mat := _material(_skin_texture())
	skin_mat.set_shader_parameter("tint", Color(0.6, 0.58, 0.6))
	skin_mat.set_shader_parameter("wet_floor", 0.12)
	am.surface_set_material(0, skin_mat)
	var solid_mat := _material(world._white)
	solid_mat.set_shader_parameter("wet", 1.3)
	solid_mat.set_shader_parameter("gloss", 60.0)
	solid_mat.set_shader_parameter("wet_floor", 1.0)
	am.surface_set_material(1, solid_mat)
	body = MeshInstance3D.new()
	body.name = "Body"
	body.mesh = am
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# (It crosses the whole set: never culled.)
	body.custom_aabb = AABB(Vector3(-30, -5, -30), Vector3(80, 20, 100))
	skel.add_child(body)
	body.skeleton = NodePath("..")
	body.skin = skel.create_skin_from_rest_transforms()


func vertex_count() -> int:
	var n := 0
	for s in body.mesh.get_surface_count():
		n += (body.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return n


# ==================================================================== the pose

## Where its chest is along the path at t.
func chest_s(t: float) -> float:
	return TapeWorld._hermite(KEYS, t)


func speed(t: float) -> float:
	return absf(chest_s(t + 0.05) - chest_s(t - 0.05)) / 0.1


## How far through its gait (strides; the fraction is where in a stride).
func gait(t: float) -> float:
	return (chest_s(t) - _g0) / STRIDE


## The spine's height at s offset `o` from the chest (it ducks under the door).
func _spine_y(o: float, s: float) -> float:
	var y: float = SPINE_Y[0]
	for i in range(1, 4):
		if o >= float(SPINE_O[i - 1]):
			var u := clampf((o - float(SPINE_O[i - 1])) / (float(SPINE_O[i]) - float(SPINE_O[i - 1])), 0.0, 1.0)
			y = lerpf(float(SPINE_Y[i - 1]), float(SPINE_Y[i]), u)
	var dd: float = (s - world.door_s) / 0.75
	return y - 0.38 * exp(-dd * dd)


## A direction (out, up, forward) in the path's frame at s, `sd` the side.
func _fdir(fr: Transform3D, v: Vector3, sd: float) -> Vector3:
	return fr.basis.x * v.x * sd + Vector3.UP * v.y - fr.basis.z * v.z


## Limb k's n-th plant: [point, normal]. Where a ray from its root (with the
## body in the middle of that step's stance) along its reach meets a wall,
## the floor or the ceiling. Never on the door's line (it lands short).
func plant(k: int, n: int) -> Array:
	var key := k * 1000000 + n + 500000
	if _plants.has(key):
		return _plants[key]
	var lim: Dictionary = LIMBS[k >> 1]
	var sd := _side(k)
	var g_mid := _g0 + (float(n) - float(PHASE[k]) + (1.0 - DUTY) * 0.5) * STRIDE
	var at: Vector3 = lim.at
	var s_root := g_mid + at.z
	var fr: Transform3D = world.path_frame(s_root)
	var from := fr.origin + fr.basis.x * at.x * sd + Vector3.UP * (_spine_y(at.z, s_root) + at.y)
	var hit: Array = world.surface_hit(from, _fdir(fr, lim.dir, sd), 3.5)
	var p: Vector3 = hit[0]
	if p.z > TapeWorld.DOOR_Z0 - 0.3 and p.z < TapeWorld.DOOR_Z1 + 0.3 and p.x > TapeWorld.DOOR_X - 0.15 and p.x < TapeWorld.DOOR_X + 0.25:
		p.x = TapeWorld.DOOR_X - 0.15
		hit = [p, hit[1]]
	_plants[key] = hit
	return hit


## Where limb k's hand or spike is at gait position g: [point, normal,
## planted?]. Planted for the stance; in the air for the swing, lifting off the
## wall and swinging to the next plant.
func limb_target(k: int, g: float) -> Array:
	var u := g + float(PHASE[k])
	var n := floori(u)
	var f := u - n
	if f < 1.0 - DUTY:
		var p := plant(k, n)
		return [p[0], p[1], true]
	var w := (f - (1.0 - DUTY)) / DUTY
	var a := plant(k, n)
	var b := plant(k, n + 1)
	var e := smoothstep(0.0, 1.0, w)
	var nrm: Vector3 = (a[1] as Vector3).lerp(b[1], e)
	nrm = nrm.normalized() if nrm.length() > 0.01 else Vector3.UP
	var lift := sin(PI * w) * 0.28
	var pt: Vector3 = (a[0] as Vector3).lerp(b[0], e) + nrm * lift
	return [pt, nrm, false]


## The head's target: [eye position, roll (radians)]. Low, on its neck ahead of
## the chest; still, it drifts and twitches; chasing, it bobs and swings out
## to keep the camera in its eye. Held behind the door until it bursts.
func head_target(t: float, c: float, cam: Transform3D) -> Array:
	var chase := smoothstep(18.0, 19.0, t)
	var fwd := lerpf(1.2, 1.3, chase)
	var hs := c + fwd
	if t > TapeWorld.T_SLAM - 0.3:
		hs = minf(hs, world.door_s - 0.25 + maxf(0.0, t - TapeWorld.T_BURST) * 8.0)
	var fr: Transform3D = world.path_frame(hs)
	var cam_lat: float = (cam.origin - fr.origin).dot(fr.basis.x)
	var lat := lerpf(0.12, clampf(cam_lat * 0.5, -0.35, 0.35), chase)
	var y := lerpf(1.05, 1.2, chase)
	var mv := clampf(speed(t) / 1.5, 0.0, 1.0)
	var gp := gait(t)
	y += 0.05 * mv * sin(gp * TAU * 2.0)
	lat += 0.06 * mv * sin(gp * TAU + 1.2)
	# Still: a slow drift, and now and then it jerks.
	var roll := deg_to_rad(8.0) * sin(t * 0.55) * (1.0 - chase) + deg_to_rad(5.0) * sin(t * 2.3) * chase
	var drift := Vector3(sin(t * 0.37) * 0.03, sin(t * 0.51 + 1.0) * 0.02, 0.0) * (1.0 - chase)
	for tw in TWITCH:
		var d: float = t - tw
		if d > 0.0 and d < 1.5:
			roll += deg_to_rad(22.0) * exp(-d * 5.0) * (1.0 if int(tw) % 2 == 0 else -1.0)
			drift.y -= 0.05 * exp(-d * 6.0)
	var p := fr.origin + fr.basis.x * (lat + drift.x) + Vector3.UP * (y + drift.y)
	return [p, roll]


## Pose it for tape time t (`cam` is where the camera is: its head is locked
## on it). `script` (TapeWorld.thing_script, after he falls) takes over its
## arms ("hands": [point, normal, weight, planted?] for limbs 0 and 1), how
## low it crouches ("crouch") and where its head goes ("head").
func pose_at(t: float, cam: Transform3D, script := {}) -> void:
	var c := chest_s(t)
	var g := gait(t)
	var mv := clampf(speed(t) / 1.5, 0.0, 1.0)
	# Its body: along the path under the ceiling. Moving, it bobs as each group
	# of limbs lands, sways, rolls.
	var bob := -0.035 * mv * (0.5 - 0.5 * cos(g * TAU * 2.0))
	var sway := 0.05 * mv * sin(g * TAU)
	var roll := deg_to_rad(5.0) * mv * sin(g * TAU + 0.5)
	bob -= CROUCH * float(script.get("crouch", 0.0))
	var pts: Array[Vector3] = []
	var rights: Array[Vector3] = []
	for i in 4:
		var o: float = SPINE_O[i]
		var fr: Transform3D = world.path_frame(c + o)
		pts.append(fr.origin + fr.basis.x * sway + Vector3.UP * (_spine_y(o, c + o) + bob))
		rights.append(fr.basis.x.rotated(fr.basis.z, roll))
	for i in 3:
		pose_glob[i] = Transform3D(_bb(pts[i + 1] - pts[i], rights[i]), pts[i])
	# The head, locked on the camera, hanging from the neck.
	var ht := head_target(t, c, cam)
	var eye: Vector3 = ht[0]
	var hs: Dictionary = script.get("head", {})
	if not hs.is_empty():
		# Down into the lens: over the top, then down to it.
		eye = eye.lerp(hs.mid, hs.u1).lerp(hs.final, hs.u2)
	var f: Vector3 = (cam.origin - eye).normalized()
	var a := Vector3.DOWN - f * Vector3.DOWN.dot(f)
	a = (a.normalized() if a.length() > 0.01 else Vector3.FORWARD).rotated(f, ht[1])
	if not hs.is_empty() and float(hs.turn) > 0.0:
		# (its head turns on its side, to the camera's: right way up on the tape)
		var want: Vector3 = hs.axis
		want = want - f * want.dot(f)
		if want.length() > 0.01:
			a = a.slerp(want.normalized(), hs.turn)
			a = (a - f * a.dot(f)).normalized()
	var crown := eye - a * EYE_V - f * EYE_Z
	var nb: Vector3 = pts[3]
	var nfr: Transform3D = world.path_frame(c + 0.4)
	var ik := TapeFilmer.ik2(nb, crown, NECK_LEN, NECK_LEN, nb - nfr.basis.z * 0.5 + Vector3.UP * 0.6)
	var mid: Vector3 = ik[0]
	var cr: Vector3 = ik[1]
	pose_glob[B_NECK0] = Transform3D(_bb(mid - nb, rights[3]), nb)
	pose_glob[B_NECK1] = Transform3D(_bb(cr - mid, rights[3]), mid)
	pose_glob[B_HEAD] = Transform3D(Basis(a.cross(-f), a, -f), cr)
	eye_pos = cr + a * EYE_V + f * EYE_Z
	# The limbs.
	for k in N_LIMBS:
		var lim: Dictionary = LIMBS[k >> 1]
		var sd := _side(k)
		var bu := B_LIMB0 + k * 3
		var lens: Array = lim.len
		var root: Vector3 = pose_glob[int(lim.root)] * _root_local[k]
		var lt := limb_target(k, g)
		planted[k] = lt[2]
		var tgt: Vector3 = lt[0]
		var nrm: Vector3 = lt[1]
		if k < 2 and script.has("hands"):
			var hh: Array = script.hands[k]
			var w: float = hh[2]
			tgt = tgt.lerp(hh[0], w)
			nrm = nrm.lerp(hh[1], w).normalized()
			if w > 0.5:
				planted[k] = hh[3]
		var ap := tgt - root
		var along := ap - nrm * ap.dot(nrm)
		along = along.normalized() if along.length() > 0.01 else -nrm.cross(Vector3.RIGHT).normalized()
		var tip_dir: Vector3
		var wrist: Vector3
		if lim.hand:
			# The palm flat on the wall, the fingers pointing on along it.
			wrist = tgt - along * 0.16 + nrm * 0.06
		else:
			# The spike driven into it.
			tip_dir = (-nrm * 0.7 + along * 0.3).normalized()
			wrist = tgt - tip_dir * float(lens[2])
		var fr: Transform3D = world.path_frame(c + (lim.at as Vector3).z)
		var pole := root + _fdir(fr, lim.pole, sd)
		var r := TapeFilmer.ik2(root, wrist, float(lens[0]), float(lens[1]), pole)
		var el: Vector3 = r[0]
		var wr: Vector3 = r[1]
		var bend := (el - root).cross(wr - root)
		if bend.length() < 0.0001:
			bend = fr.basis.x
		pose_glob[bu] = Transform3D(_bb(el - root, bend), root)
		pose_glob[bu + 1] = Transform3D(_bb(wr - el, bend), el)
		if lim.hand:
			pose_glob[bu + 2] = Transform3D(Basis(along.cross(nrm), along, nrm), wr)
		else:
			pose_glob[bu + 2] = Transform3D(_bb(tgt - wr, bend), wr)
	_commit()


## The global poses -> the skeleton's (local) bone poses.
func _commit() -> void:
	for b in pose_glob.size():
		var p := parent_of[b]
		var l: Transform3D = pose_glob[b] if p < 0 else pose_glob[p].affine_inverse() * pose_glob[b]
		skel.set_bone_pose_position(b, l.origin)
		skel.set_bone_pose_rotation(b, l.basis.orthonormalized().get_rotation_quaternion())
		skel.set_bone_pose_scale(b, Vector3.ONE)


func planted_count() -> int:
	var n := 0
	for p in planted:
		if p:
			n += 1
	return n


## F3: where it is, how far behind him, how many limbs are down.
func debug(t: float) -> String:
	var gap: float = world.body_s(t) - chest_s(t)
	var mode := "still" if speed(t) < 0.2 else "MOVING %.1f m/s" % speed(t)
	return "thing %s s %.1f (%.1f m behind him) limbs down %d/8" % [mode, chest_s(t), gap, planted_count()]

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
## the floor. It's the game's concept drawing made flesh: a starved human
## torso (every rib, a pinched waist, the belly torn open and its guts hanging
## out of it), two long human arms ending in hands with too-long fingers and
## black nails, six thin scythe legs with a spur at every knee. Its head hangs
## low on a long sinewy neck, locked on the camera, and it's a MAN'S HEAD, a
## real one, a little too big, hung upside down: the neck goes in under his
## jaw, so his chin is at the top and the crown of his head at the bottom. A
## dead man's face, pale, the blood pooled dark in his forehead (he hangs head
## down), short dark hair, stubble. His eyes wide open, the whites all round,
## staring at the camera, never blinking. A nosebleed run the wrong way, up
## over his face into his hair. His jaw on its own bone: it drops open further
## than a jaw can (the corners of the mouth stretch, spit strings between
## ordinary yellow teeth), into a black hole. It crawls by moving its
## limbs alternately: two groups of four, each limb's hand or blade planting
## where a ray from its body meets a wall, two-bone IK doing the rest. Still,
## every limb is planted and only its head moves. Chasing, the limbs slap
## down in a fast rhythm.
##
## Everything is a pure function of tape time (pose_at): a plant is worked out
## from its step number, never from the last frame, so it seeks anywhere.

## Near-black, wet, like the concept's charcoal; raw where it's split.
const SKIN := Color(0.24, 0.23, 0.23)
const SKIN_BACK := Color(0.11, 0.105, 0.11)
const SKIN_LIT := Color(0.38, 0.36, 0.35)
const RAW := Color(0.46, 0.12, 0.1)
const GUM := Color(0.5, 0.21, 0.2)
const BONE := Color(0.62, 0.57, 0.46)
const TOOTH := Color(0.66, 0.6, 0.45)
const NAIL := Color(0.06, 0.05, 0.05)
const GUT := Color(0.36, 0.1, 0.1)
const PUPIL := Color(0.01, 0.01, 0.01)
## His head: a dead man's skin, the blood settled dark into the lowest part of
## it (his forehead, his scalp), dead lips, red-rimmed eyes.
const FACE := Color(0.39, 0.375, 0.35)
const FACE_SHADOW := Color(0.24, 0.19, 0.2)
const BRUISE := Color(0.36, 0.26, 0.3)
const LIVOR := Color(0.25, 0.14, 0.18)
const SOCKET := Color(0.15, 0.095, 0.105)
const HAIR := Color(0.055, 0.045, 0.04)
const LIP := Color(0.43, 0.35, 0.39)
const LID := Color(0.45, 0.24, 0.24)
const SCLERA := Color(0.6, 0.55, 0.46)
const IRIS := Color(0.13, 0.11, 0.09)
const BLOOD := Color(0.3, 0.035, 0.035)

## The bones. Limb k is 6 + 3k (upper), +1 (lower), +2 (its hand or blade);
## then its lower jaw.
const B_PELVIS := 0
const B_ABDOMEN := 1
const B_CHEST := 2
const B_NECK0 := 3
const B_NECK1 := 4
const B_HEAD := 5
const B_LIMB0 := 6
const N_LIMBS := 8
const B_JAW := B_LIMB0 + N_LIMBS * 3
## His head is a man's, HS times life size. (Head space: +Y from under his
## chin, where the neck goes in, to his crown; -Z his face. Upside down, so
## +Y is down.) Everything about the head is written in life-size units and
## scaled by HS.
const HS := 1.25
## The jaw's hinge (in front of his ears). Opening, it swings his chin away
## from his nose and back, and drops out of its sockets (dislocates).
const JAW_HINGE := Vector3(0.0, 0.11875, 0.025)
const JAW_DROP := -0.02
const JAW_ROT := -0.62
## The spine's joints: s offsets from the chest (+ = the way it faces), and
## their heights (its back right up under the ceiling).
## It's big: its body over a metre wide and nearly a metre deep, filling the
## top of the corridor, its back up against the ceiling.
const SPINE_O := [-1.2, -0.6, 0.0, 0.55]
const SPINE_Y := [1.85, 1.86, 1.78, 1.55]
const NECK_LEN := 0.5
const HEAD_LEN := 0.325
## Between his eyes, on the head (along its long axis, out of his face: the
## front of his eyes).
const EYE_V := 0.14375
const EYE_Z := 0.1
## How far apart his eyes are (each this far either side).
const EYE_X := 0.04
## The limbs, in left/right pairs (k even = left): which bone they hang from,
## where (side, up, s offset from the chest), which way they reach for a wall
## (out, up, forward), where the knee or elbow points (out, up, forward), the
## bone lengths and radii, and whether it ends in a hand (else a spike).
const LIMBS := [
	# 0/1 the arms: from under the chest, forward and down to the walls ahead, hands flat on them
	{"root": B_CHEST, "at": Vector3(0.4, -0.12, 0.3), "dir": Vector3(0.45, -0.45, 0.9), "pole": Vector3(0.6, 0.6, -0.2),
		"len": [1.0, 1.0, 0.38], "r": [0.055, 0.04, 0.03], "hand": true},
	# 2/3 forward and up into the top corners, ahead (the knees out and down)
	{"root": B_CHEST, "at": Vector3(0.38, 0.22, 0.0), "dir": Vector3(0.35, 0.2, 0.95), "pole": Vector3(0.7, -0.6, 0.1),
		"len": [0.95, 0.95, 0.26], "r": [0.05, 0.036, 0.026], "hand": false},
	# 4/5 out and back to the walls (the knees up by the ceiling: a spider's)
	{"root": B_ABDOMEN, "at": Vector3(0.36, -0.05, -0.55), "dir": Vector3(0.4, -0.3, -0.9), "pole": Vector3(0.4, 1.0, 0.0),
		"len": [0.9, 0.95, 0.26], "r": [0.05, 0.036, 0.026], "hand": false},
	# 6/7 down and back to where the floor meets the walls (the longest)
	{"root": B_PELVIS, "at": Vector3(0.36, -0.2, -1.1), "dir": Vector3(0.3, -1.0, -0.55), "pole": Vector3(0.75, 0.8, 0.1),
		"len": [1.2, 1.25, 0.3], "r": [0.055, 0.04, 0.028], "hand": false},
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
	# The lower jaw, hinged on the head.
	rest_glob.append(rest_glob[B_HEAD] * Transform3D(Basis.IDENTITY, JAW_HINGE))
	names.append("jaw")
	parents.append(B_HEAD)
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
func _tube(buf: Buf, bone: int, xf: Transform3D, rings: Array, sides: int, first := -1, last := -1, solid := false,
		dark_top := 0.0, vscale := 1.1) -> void:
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
			var t2 := Vector2(float(si) / sides, vv * vscale)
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


## A tube along a curve (model space): `pts`, a radius and a colour for each
## (or one for all), and each point's skinning [bones, weights] (or one for
## all). Solid colour. Bones a vertex at a time means a strand between two
## bones stretches (the spit between its teeth, its cheeks).
func _strand(buf: Buf, pts: Array, radii: Array, cols: Array, bw: Array, sides := 4, normals_in := false) -> void:
	var base := buf.v.size()
	var n := pts.size()
	var px := Vector3.ZERO
	for i in n:
		var p: Vector3 = pts[i]
		var tng: Vector3 = (pts[mini(i + 1, n - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)
		tng = tng.normalized() if tng.length() > 0.00001 else Vector3.UP
		var x: Vector3
		if i == 0:
			x = tng.cross(Vector3.UP if absf(tng.y) < 0.9 else Vector3.RIGHT).normalized()
		else:
			x = px - tng * px.dot(tng)
			x = x.normalized() if x.length() > 0.0001 else tng.cross(Vector3.RIGHT).normalized()
		px = x
		var y := tng.cross(x)
		var r: float = radii[i] if radii.size() > 1 else radii[0]
		var col: Color = cols[i] if cols.size() > 1 else cols[0]
		var b: Array = bw[i] if bw.size() > 1 else bw[0]
		for s in sides + 1:
			var th := TAU * float(s) / sides
			var nn := x * cos(th) + y * sin(th)
			buf.vert(p + nn * r, -nn if normals_in else nn, Vector2(0.5, 0.5), col, b[0], b[1])
	for i in n - 1:
		for s in sides:
			var a := base + i * (sides + 1) + s
			var c2 := a + sides + 1
			buf.tri(a, a + 1, c2 + 1)
			buf.tri(a, c2 + 1, c2)


## A strip of skin across a list of rows (model space), each row a list of
## points; each row's skinning [bones, weights]. Its normals point to
## `look` (the side that's seen). The mouth's walls: rows from the palate to
## the jaw, stretching as it drops.
func _sheet(buf: Buf, rows: Array, cols: Array, bw: Array, look: Vector3) -> void:
	var base := buf.v.size()
	var nr := rows.size()
	var nc: int = (rows[0] as Array).size()
	for ri in nr:
		var row: Array = rows[ri]
		var b: Array = bw[ri]
		for ci in nc:
			var p: Vector3 = row[ci]
			var nn := (look - p).normalized()
			buf.vert(p, nn, Vector2(0.5, 0.5), cols[ri] if cols.size() > 1 else cols[0], b[0], b[1])
	for ri in nr - 1:
		for ci in nc - 1:
			var a := base + ri * nc + ci
			buf.tri(a, a + 1, a + nc + 1)
			buf.tri(a, a + nc + 1, a + nc)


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


static func _wa(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)


## A ring list's radii (rx, rz) at v.
static func _ring_r(rings: Array, v: float) -> Vector2:
	for i in range(1, rings.size()):
		var a: Array = rings[i - 1]
		var b: Array = rings[i]
		if v <= float(b[0]):
			var u := clampf((v - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.0001), 0.0, 1.0)
			return Vector2(lerpf(a[1], b[1], u), lerpf(a[2], b[2], u))
	var l: Array = rings[rings.size() - 1]
	return Vector2(l[1], l[2])


## Smooth value noise on an n x n grid that wraps.
static func _grid(rng: RandomNumberGenerator, n: int) -> Array:
	var g := []
	for j in n:
		var row := []
		for i in n:
			row.append(rng.randf())
		g.append(row)
	return g


static func _vnoise(g: Array, n: int, fx: float, fy: float) -> float:
	var ix := int(floor(fx))
	var iy := int(floor(fy))
	var tx := fx - ix
	var ty := fy - iy
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)
	var a: float = lerpf(g[posmod(iy, n)][posmod(ix, n)], g[posmod(iy, n)][posmod(ix + 1, n)], tx)
	var b: float = lerpf(g[posmod(iy + 1, n)][posmod(ix, n)], g[posmod(iy + 1, n)][posmod(ix + 1, n)], tx)
	return lerpf(a, b, ty)


## One texel of its skin from a noise value: blotched near-black, paler where
## it's wet (alpha 1 = wet).
static func _skin_px(nv: float) -> Color:
	if nv < 0.36:
		return _wa(SKIN.lerp(SKIN_BACK, clampf((0.36 - nv) * 3.5, 0.0, 1.0)), 0.0)
	if nv > 0.64:
		return _wa(SKIN.lerp(SKIN_LIT, clampf((nv - 0.64) * 3.5, 0.0, 1.0)), 1.0)
	return _wa(SKIN, 0.0)


## Draw a wandering line (veins, wrinkles) into `img`, wrapping.
static func _scrawl(img: Image, rng: RandomNumberGenerator, p: Vector2, d: Vector2, steps: int, col: Color, k: float,
		turn := 0.5, wet := -1.0) -> void:
	var s := img.get_width()
	for i in steps:
		var px := int(fposmod(p.x, s))
		var py := int(fposmod(p.y, s))
		var c := img.get_pixel(px, py).lerp(col, k)
		c.a = c.a if wet < 0.0 else wet
		img.set_pixel(px, py, c)
		d = d.rotated(rng.randf_range(-turn, turn)).normalized()
		p += d


## Its skin: 64 px, mottled near-black, paler wet patches, veins, and the
## faint lines of skin stretched too tight over too little.
func _skin_texture() -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var g := _grid(rng, 8)
	for y in 64:
		for x in 64:
			img.set_pixel(x, y, _skin_px(_vnoise(g, 8, x / 8.0, y / 8.0) + rng.randf_range(-0.12, 0.12)))
	# Stretch marks: short pale-dark streaks along its length.
	for i in 22:
		var x0 := rng.randi() % 64
		var y0 := rng.randi() % 64
		for j in rng.randi_range(4, 11):
			var px := posmod(x0 + int(j * 0.2), 64)
			var py := posmod(y0 + j, 64)
			img.set_pixel(px, py, _wa(img.get_pixel(px, py).lerp(SKIN_BACK * 0.6, 0.5), 0.0))
	# Veins: dark-red threads.
	for i in 9:
		_scrawl(img, rng, Vector2(rng.randf() * 64.0, rng.randf() * 64.0), Vector2.from_angle(rng.randf() * TAU), 40,
				GUT * 0.55, 0.55)
	return ImageTexture.create_from_image(img)


## His face, painted (PS1: the detail is the texture), 256 px: x round his
## head (s, his face in the middle, more texels on it: _head_th), y up it from
## under his chin (v -0.03) to his crown (0.26). Painted where things are on a
## man (life size: each texel's s and v back to x across his face): dead pale
## skin, bruised, the blood settled dark toward his crown; short dark hair;
## eyebrows (under his eyes: he's upside down); the sockets dark, red round
## the eyes; the folds from his nose to his mouth; dead blue-grey lips;
## stubble; a nosebleed run the wrong way, up his face into his hair. Under
## his jaw, a raw seam where his skin ends and its own begins.
func _face_texture() -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6661
	var S := 256
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var g := _grid(rng, 32)
	var g2 := _grid(rng, 32)
	var sn := PackedFloat32Array()
	var cs := PackedFloat32Array()
	for tx in S:
		var th := _head_th((tx + 0.5) / S)
		sn.append(sin(th))
		cs.append(cos(th))
	for ty in S:
		var v := (ty + 0.5) / S * 0.29 - 0.03
		var hw := _prof(v).x
		for tx in S:
			var x := sn[tx] * hw
			var ax := absf(x)
			var cz := cs[tx]
			var nv := _vnoise(g, 32, tx / 8.0, ty / 8.0)
			var fn := rng.randf_range(-0.03, 0.03)
			var col := FACE * lerpf(0.8, 1.08, nv) + Color(fn, fn, fn, 0.0)
			var wet := 1.0 if nv > 0.74 else 0.0
			# bruised: a coarser mottling, purple
			var bz := _vnoise(g2, 32, tx / 21.0, ty / 17.0)
			if bz > 0.6:
				col = col.lerp(BRUISE, clampf((bz - 0.6) * 2.5, 0.0, 0.55))
			# the blood settled into the lowest of him: his forehead, his scalp
			col = col.lerp(LIVOR, 0.75 * smoothstep(0.115, 0.225, v) * lerpf(0.75, 1.1, nv))
			if cz > 0.15 and v > -0.01 and v < 0.16:
				# the sockets bruised dark, the skin round his eyes raw-red; bags
				for sx in [-0.032, 0.032]:
					var r := Vector2((x - sx) / 0.023, (v - 0.116) / 0.018).length()
					if r < 1.0:
						col = col.lerp(SOCKET, 0.75 * (1.0 - smoothstep(0.4, 1.0, r)))
						if r < 0.62:
							col = col.lerp(LID, 0.3)
							wet = 1.0
					var bag := Vector2((x - sx * 1.05) / 0.021, (v - 0.1) / 0.0055).length()
					if bag < 1.0:
						col = col.lerp(SOCKET, 0.4 * (1.0 - bag))
				# shade down the sides of his nose, under it, under his lip
				if v > 0.09 and v < 0.13 and ax > 0.007 and ax < 0.022:
					col = col.darkened(0.1 * _bump((ax - 0.014) / 0.008))
				col = col.darkened(0.1 * _bump(Vector2(x / 0.024, (v - 0.073) / 0.007).length()))
				col = col.darkened(0.28 * _bump(Vector2(x / 0.024, (v - 0.029) / 0.005).length()))
				# the folds from his nose down to the corners of his mouth
				if v > 0.04 and v < 0.088 and ax < 0.045:
					var u := clampf((0.084 - v) / 0.038, 0.0, 1.0)
					var fx := lerpf(0.02, 0.032, u) + 0.004 * sin(u * PI)
					var dd := absf(ax - fx)
					if dd < 0.003:
						col = col.darkened(0.38 * (1.0 - dd / 0.003) * (1.0 - u * 0.4))
					elif ax > fx and dd < 0.007:
						col = col.lightened(0.06 * (1.0 - dd / 0.007))
				# his nostrils
				var nos := Vector2((ax - 0.0085) / 0.0035, (v - 0.0785) / 0.0028).length()
				if nos < 1.0:
					col = col.lerp(Color(0.06, 0.01, 0.01), 0.92 * (1.0 - smoothstep(0.5, 1.0, nos)))
					wet = 1.0
				# his lips: dead, blue-grey, cracked; the line of his mouth, torn
				# a little at the corners
				var lip := false
				if v >= MOUTH_V:
					lip = Vector2(x / 0.028, (v - MOUTH_V) / (0.0095 - 0.0025 * _bump(ax / 0.007))).length() < 1.0
				else:
					lip = Vector2(x / 0.026, (v - MOUTH_V) / 0.0115).length() < 1.0
				if lip:
					col = LIP * lerpf(0.82, 1.08, nv)
					if fposmod(x * 1300.0 + nv * 2.0, 1.0) < 0.14:
						col = col.darkened(0.3)
					wet = 1.0
				elif v > -0.006 and ((v < 0.043) or (v < 0.071 and v > 0.056 and ax < 0.03 and not (ax < 0.015 and v > 0.066))
						or (v < 0.075 and cz < 0.75)):
					# stubble: his jaw, his chin, over his lip
					col = col.lerp(Color(0.25, 0.23, 0.25), 0.16)
					if rng.randf() < 0.3:
						col = col.lerp(HAIR, 0.32)
				if absf(v - MOUTH_V) < 0.0013 and ax < 0.029:
					col = RAW * 0.25
					wet = 1.0
				if ax > 0.024 and ax < 0.034 and absf(v - MOUTH_V) < 0.0032 * (1.0 - (ax - 0.024) / 0.01):
					col = col.lerp(RAW * 0.7, 0.85)
					wet = 1.0
				# creases across his forehead
				if ax < 0.048 and v > 0.146 and v < 0.176:
					for k in 3:
						var vc := 0.151 + k * 0.0085 + 0.0012 * sin(x * 140.0 + k * 2.0) + 0.0016 * (ax / 0.048) * (ax / 0.048)
						if absf(v - vc) < 0.0009:
							col = col.darkened(0.2 * (1.0 - ax / 0.048))
				# eyebrows, on the ridge (under his eyes, the way he hangs)
				if ax > 0.009 and ax < 0.058:
					var q := (ax - 0.009) / 0.049
					var vb := 0.1355 + 0.0055 * sin(PI * minf(q * 1.25, 1.0)) - 0.003 * q
					if absf(v - vb) < lerpf(0.0034, 0.0013, q):
						var hn := _vnoise(g2, 32, tx / 1.5, ty / 4.0)
						col = col.lerp(HAIR * 1.4, clampf(hn * 0.45, 0.0, 0.4))
			# his hair: cropped short, dark, dry (an M at the temples)
			var hl := lerpf(0.05, 0.178, smoothstep(-0.3, 0.6, cz)) + 0.004 * sin(tx * 0.9) + 0.006 * (nv - 0.5)
			hl += 0.01 * _bump((cz - 0.72) / 0.16)
			if v > hl - 0.008:
				# (cropped short: the scalp through it)
				var hn := _vnoise(g2, 32, tx / 1.2, ty / 6.0)
				var k := smoothstep(hl - 0.008, hl + 0.01, v) * (0.92 if rng.randf() < 0.6 else 0.7)
				col = col.lerp(HAIR * lerpf(0.6, 1.9, hn), k)
				wet = 0.0
			# (shaded round his sides: the torch is beside the lens, and flat
			# light makes a mask of a face)
			col = col.darkened(0.45 * (1.0 - smoothstep(0.05, 0.8, cz)))
			# under his jaw: his skin gives out, raw, and its own begins
			if v < -0.002:
				col = col.lerp(_skin_px(nv), smoothstep(-0.003, -0.013, v))
				var vr := -0.007 + 0.0025 * sin(tx * 0.61) + 0.003 * (nv - 0.5)
				if absf(v - vr) < 0.0009:
					col = RAW * lerpf(0.35, 0.55, nv)
					wet = 1.0
			img.set_pixel(tx, ty, _wa(col, wet))
	# Veins at his temples, purple.
	for i in 8:
		var sd := -1.0 if i % 2 == 0 else 1.0
		var p := _tex_at(sd * rng.randf_range(0.058, 0.068), rng.randf_range(0.11, 0.15), S)
		_scrawl(img, rng, p, Vector2.from_angle(rng.randf() * TAU), 30, Color(0.3, 0.14, 0.22), 0.45, 0.5, 0.0)
	# A nosebleed run the wrong way (he hangs upside down): out of his nostrils,
	# up over his nose, between his eyes, up his forehead into his hair. Spit
	# and blood from the corner of his mouth, up his cheek to his eye.
	_trail(img, rng, Vector2(-0.0085, 0.08), Vector2(-0.007, 0.205), 0.0022, S)
	_trail(img, rng, Vector2(0.0085, 0.08), Vector2(0.015, 0.165), 0.0015, S)
	_trail(img, rng, Vector2(0.027, 0.049), Vector2(0.052, 0.104), 0.0011, S)
	return ImageTexture.create_from_image(img)


## The texel (x, y) of the face texture (S px) at x across his face, v up it.
static func _tex_at(x: float, v: float, S: int) -> Vector2:
	var t := asin(clampf(x / maxf(_prof(v).x, 0.001), -1.0, 1.0)) / PI
	var y := t
	for i in 6:
		y -= (0.35 * y + 0.65 * y * y * y - t) / (0.35 + 1.95 * y * y)
	return Vector2((y + 1.0) * 0.5 * S, (v + 0.03) / 0.29 * S)


## A trail of blood on his face (life size, a to b), `w` wide, wandering,
## thinning out; wet.
static func _trail(img: Image, rng: RandomNumberGenerator, a: Vector2, b: Vector2, w: float, S: int) -> void:
	var n := int(a.distance_to(b) / 0.0007)
	var wob := rng.randf() * 10.0
	for i in n + 1:
		var u := float(i) / n
		var p := a.lerp(b, u)
		p.x += 0.003 * sin(u * 7.0 + wob) * sin(PI * u)
		var ry := w * lerpf(1.0, 0.5, u) * (1.0 + 0.3 * sin(u * 23.0 + wob)) * S / 0.29
		_dab(img, _tex_at(p.x, p.y, S), ry * 1.8, ry, BLOOD * lerpf(1.0, 0.7, u), 0.85)


static func _dab(img: Image, c: Vector2, rx: float, ry: float, col: Color, k: float) -> void:
	var s := img.get_width()
	for y in range(int(c.y - ry) - 1, int(c.y + ry) + 2):
		for x in range(int(c.x - rx) - 1, int(c.x + rx) + 2):
			var d := Vector2((x + 0.5 - c.x) / maxf(rx, 0.5), (y + 0.5 - c.y) / maxf(ry, 0.5)).length()
			if d < 1.0 and y >= 0 and y < s:
				var px := posmod(x, s)
				img.set_pixel(px, y, _wa(img.get_pixel(px, y).lerp(_wa(col, 1.0), k * (1.0 - d * d)), 1.0))


func _material(tex: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://scenes/tape/thing3d.gdshader")
	m.set_shader_parameter("albedo_tex", tex)
	return m


## A row of teeth on an arc round the front of the mouth (frame `xf`, bone
## `bone`): `n` of them, pointing `dir_y` (along the head's Y), `lmin`..`lmax`
## long; `wscale` how thick, `crook` how crooked (and, crooked, pointed).
## Yellow, a few of them gone grey or black.
func _teeth(buf: Buf, bone: int, xf: Transform3D, c: Vector3, rx: float, rz: float, n: int, dir_y: float,
		lmin: float, lmax: float, seed_n: int, span := 78.0, dim := 1.0, wscale := 1.0, crook := 0.3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var tip := 0.25 if crook >= 0.2 else 0.8
	for i in n:
		var a := deg_to_rad(lerpf(-span, span, (float(i) + rng.randf_range(-1.0, 1.0) * crook) / maxf(n - 1, 1)))
		var base := c + Vector3(sin(a) * rx, 0.0, -cos(a) * rz)
		var front := cos(a)
		var L := lerpf(lmin, lmax, rng.randf()) * lerpf(0.7, 1.0, front)
		var d := Vector3(rng.randf_range(-crook, crook), dir_y, -rng.randf_range(-0.5, 1.3) * crook * front).normalized()
		var w := lerpf(0.0065, 0.0105, front) * rng.randf_range(0.85, 1.15) * wscale
		var col := TOOTH * rng.randf_range(0.75, 1.05) * dim
		var roll := rng.randf()
		if roll < 0.15:
			col = TOOTH * 0.45
		elif roll < 0.21:
			col = NAIL * 2.0
		_strand(buf, [xf * base, xf * (base + d * L * 0.55), xf * (base + d * L)], [w, w * 0.95, w * tip],
				[_wa(col, 0.7 if crook >= 0.2 else 0.25)], [[[bone], [1.0]]], 4)


## A strand on an arc round the front of the mouth (the gums).
func _arc(buf: Buf, bone: int, xf: Transform3D, c: Vector3, rx: float, rz: float, span: float, r: float, col: Color) -> void:
	var pts := []
	for j in 9:
		var a := deg_to_rad(lerpf(-span, span, float(j) / 8.0))
		pts.append(xf * (c + Vector3(sin(a) * rx, 0.0, -cos(a) * rz)))
	_strand(buf, pts, [r], [col], [[[bone], [1.0]]], 4)


const CHEST_RINGS := [[0.0, 0.26, 0.21, 1.25], [0.12, 0.3, 0.24, 1.3], [0.26, 0.32, 0.25, 1.25],
		[0.38, 0.31, 0.23, 1.3], [0.46, 0.25, 0.19, 1.2], [0.52, 0.13, 0.11], [0.56, 0.065, 0.065]]
## His head's shape (life size): at height v (0 under his chin, 0.26 his
## crown) its half-width, how far his face is in front of the axis and how far
## the back of his head is behind it.
const HEAD_PROF := [[-0.03, 0.045, 0.03, 0.05], [0.0, 0.056, 0.068, 0.058], [0.02, 0.062, 0.08, 0.068],
		[0.04, 0.066, 0.088, 0.077], [0.065, 0.07, 0.091, 0.086], [0.09, 0.073, 0.091, 0.092],
		[0.115, 0.074, 0.089, 0.096], [0.135, 0.075, 0.091, 0.098], [0.17, 0.075, 0.087, 0.098],
		[0.2, 0.07, 0.077, 0.092], [0.23, 0.056, 0.06, 0.072], [0.25, 0.034, 0.034, 0.044], [0.26, 0.0, 0.0, 0.0]]
## His mouth (life size): where (v) and how wide (each side of the middle).
## The skin's cut there: the ring under the cut is the jaw's, the one over it
## the head's (two rings in the same place).
const MOUTH_V := 0.047
const MOUTH_W := 0.026
const HEAD_VS := [-0.03, -0.016, 0.0, 0.012, 0.024, 0.033, 0.04, 0.047, 0.047, 0.053, 0.06, 0.067, 0.074, 0.08, 0.086,
		0.092, 0.098, 0.104, 0.109, 0.114, 0.119, 0.124, 0.129, 0.134, 0.14, 0.148, 0.158, 0.17, 0.184, 0.198, 0.212, 0.226,
		0.238, 0.248, 0.255, 0.26]
const MOUTH_RING := 7
const HEAD_SIDES := 36


## The profile at v: (half-width, front, back), smooth (a Hermite spline
## through HEAD_PROF).
static func _prof(v: float) -> Vector3:
	var P := HEAD_PROF
	var n := P.size()
	v = clampf(v, float(P[0][0]), float(P[n - 1][0]))
	var i := 1
	while i < n - 1 and v > float(P[i][0]):
		i += 1
	var v0: float = P[i - 1][0]
	var v1: float = P[i][0]
	var h := v1 - v0
	var u := (v - v0) / h
	var u2 := u * u
	var u3 := u2 * u
	var out := Vector3.ZERO
	for c in 3:
		var p0: float = P[i - 1][c + 1]
		var p1: float = P[i][c + 1]
		var m0 := (p1 - float(P[i - 2][c + 1])) / (v1 - float(P[i - 2][0])) if i >= 2 else (p1 - p0) / h
		var m1 := (float(P[i + 1][c + 1]) - p0) / (float(P[i + 1][0]) - v0) if i + 1 < n else (p1 - p0) / h
		out[c] = (2.0 * u3 - 3.0 * u2 + 1.0) * p0 + (u3 - 2.0 * u2 + u) * h * m0 + (3.0 * u2 - 2.0 * u3) * p1 + (u3 - u2) * h * m1
	return out


## Round his head: s 0..1 (the texture's x; his face at 0.5, the back of his
## head at 0 and 1) to the angle from straight out of his face (+ to +X). More
## of it is spent on his face.
static func _head_th(s: float) -> float:
	var x := 2.0 * s - 1.0
	return PI * (0.35 * x + 0.65 * x * x * x)


static func _bump(r: float) -> float:
	return 0.0 if r >= 1.0 else (1.0 - r * r) * (1.0 - r * r)


## A point on his skin (life size, head space) at height v, angle th.
static func _head_pt(v: float, th: float) -> Vector3:
	var pr := _prof(v)
	var cz := cos(th)
	var depth := lerpf(pr.z, pr.y, smoothstep(-0.35, 0.35, cz))
	var p := Vector3(sin(th) * pr.x, v, -cz * depth)
	p.z -= _face_relief(p.x, v) * smoothstep(0.15, 0.6, cz)
	return p


## His face, out of (+) and into (-) his head (life size, x across, v up it):
## his nose, the brow, the sockets, his cheekbones, lips, chin.
static func _face_relief(x: float, v: float) -> float:
	var ax := absf(x)
	var d := 0.0
	# the nose: a ridge from between his eyes to its tip (v 0.084), under it
	# back in to his lip; its wings
	if v > 0.068 and v < 0.14:
		var nu := clampf((0.132 - v) / 0.048, 0.0, 1.0)
		var prot := lerpf(0.003, 0.025, pow(nu, 1.4)) * smoothstep(0.07, 0.084, v)
		d += prot * _bump(ax / lerpf(0.0085, 0.014, nu))
	d += 0.008 * _bump(Vector2((ax - 0.015) / 0.0085, (v - 0.083) / 0.009).length())
	# the brow ridge
	d += 0.009 * _bump(Vector2(x / 0.052, (v - 0.134) / 0.011).length())
	# the sockets, sunk
	for sx in [-0.032, 0.032]:
		d -= 0.015 * _bump(Vector2((x - sx) / 0.023, (v - 0.115) / 0.016).length())
	# cheekbones; the cheeks fallen in under them, the temples hollow (a dead
	# man's: the fat gone out of his face)
	d += 0.007 * _bump(Vector2((ax - 0.046) / 0.017, (v - 0.096) / 0.013).length())
	d -= 0.008 * _bump(Vector2((ax - 0.05) / 0.016, (v - 0.068) / 0.016).length())
	d -= 0.006 * _bump(Vector2((ax - 0.066) / 0.012, (v - 0.142) / 0.02).length())
	# his lips; the dip under them; his chin
	d += 0.005 * _bump(Vector2(x / 0.031, (v - 0.054) / 0.009).length())
	d += 0.0055 * _bump(Vector2(x / 0.027, (v - 0.04) / 0.0075).length())
	d -= 0.003 * _bump(Vector2(x / 0.03, (v - 0.029) / 0.006).length())
	d += 0.007 * _bump(Vector2(x / 0.022, (v - 0.013) / 0.014).length())
	return d


## His head (HS life size, frame hx): rings round it up from under his chin,
## his face in relief, the skin cut open at his mouth. Under the cut the front
## of it is the jaw's (fading round the sides to his ears); the corners of his
## mouth half the jaw's (they stretch as it drops); the first ring is half the
## neck's.
func _head(buf: Buf, hx: Transform3D) -> void:
	var base := buf.v.size()
	var nr := HEAD_VS.size()
	var ns := HEAD_SIDES
	for ri in nr:
		var v: float = HEAD_VS[ri]
		for si in ns + 1:
			var s := float(si) / ns
			var th := _head_th(s)
			var p := _head_pt(v, th)
			var pu := _head_pt(v, th + 0.01) - _head_pt(v, th - 0.01)
			var pv := _head_pt(minf(v + 0.002, 0.26), th) - _head_pt(maxf(v - 0.002, -0.03), th)
			var nn := pu.cross(pv)
			nn = nn.normalized() if nn.length() > 0.0000001 else Vector3.DOWN
			if nn.dot(p - Vector3(0.0, v, 0.0)) < 0.0:
				nn = -nn
			if v >= 0.2599:
				nn = Vector3.UP
			var front := 1.0 - smoothstep(1.35, 1.95, absf(th))
			var wj := 0.0
			if ri <= MOUTH_RING:
				wj = front
			elif v < 0.08:
				# (the corners of his mouth, his cheeks: pulled after the jaw)
				wj = 0.5 * front * smoothstep(MOUTH_W - 0.002, MOUTH_W + 0.012, absf(p.x)) * (1.0 - smoothstep(MOUTH_V, 0.08, v))
			var bones := [B_HEAD, B_JAW]
			var weights := [1.0 - wj, wj]
			if ri == 0:
				bones = [B_NECK1, B_HEAD, B_JAW]
				weights = [0.5, 0.5 * (1.0 - wj), 0.5 * wj]
			buf.vert(hx * (p * HS), (hx.basis * nn).normalized(), Vector2(s, (v + 0.03) / 0.29), Color.WHITE, bones, weights)
	for ri in nr - 1:
		for si in ns:
			var a := base + ri * (ns + 1) + si
			var c2 := a + ns + 1
			if ri == MOUTH_RING:
				# (the lips: two rings in one place; open where his mouth is,
				# wound like the ring under them)
				var th := _head_th((si + 0.5) / ns)
				if cos(th) > 0.0 and absf(sin(th) * _prof(MOUTH_V).x) < MOUTH_W:
					continue
				var ra := a - (ns + 1)
				var cr := (buf.v[ra + 1] - buf.v[ra]).cross(buf.v[a + 1] - buf.v[ra])
				if cr.dot(buf.n[ra]) > 0.0:
					buf.i.append_array([a, c2 + 1, a + 1, a, c2, c2 + 1])
				else:
					buf.i.append_array([a, a + 1, c2 + 1, a, c2 + 1, c2])
				continue
			buf.tri(a, a + 1, c2 + 1)
			buf.tri(a, c2 + 1, c2)


## An eyeball (radius r, centre c, frame xf): looking straight out of his face
## (-Z, at the camera; turned `turn` about Y). A small iris, a pinprick of a
## pupil, the white all round it, bloodshot to the edges.
func _eyeball(buf: Buf, bone: int, xf: Transform3D, c: Vector3, r: float, turn: float, seed_n: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var lat := [0.0, 0.12, 0.2, 0.36, 0.44, 0.53, 0.85, 1.25, 1.7, 2.4, PI]
	var lon := 12
	var base := buf.v.size()
	for a in lat.size():
		var b: float = lat[a]
		var first := Color.BLACK
		for o in lon + 1:
			var ph := TAU * float(o) / lon
			var d := Vector3(sin(b) * cos(ph), sin(b) * sin(ph), -cos(b)).rotated(Vector3.UP, turn)
			var col: Color
			if b < 0.15:
				col = PUPIL
			elif b < 0.4:
				col = IRIS * (1.15 if b > 0.3 else 0.8)
			elif b < 0.5:
				col = IRIS * 0.45
			elif b < 1.0:
				col = SCLERA * rng.randf_range(0.95, 1.03)
			elif b < 1.5:
				col = SCLERA.lerp(Color(0.62, 0.22, 0.2), rng.randf_range(0.15, 0.55))
			else:
				col = SOCKET
			if o == 0:
				first = col
			elif o == lon:
				col = first
			buf.vert(xf * (c + d * r), (xf.basis * d).normalized(), Vector2(0.5, 0.5), _wa(col, 1.0), [bone], [1.0])
	for a in lat.size() - 1:
		for o in lon:
			var i0 := base + a * (lon + 1) + o
			var i2 := i0 + lon + 1
			buf.tri(i0, i0 + 1, i2 + 1)
			buf.tri(i0, i2 + 1, i2)


## His eyelids: skin a little bigger than the eyeball, over it, the eye's
## opening cut in it wide (he's staring: the white shows all round the iris),
## the rims red and wet.
func _lids(buf: Buf, bone: int, xf: Transform3D, c: Vector3, r: float) -> void:
	var ring := [[0.0, 1.02, LID, 1.0], [0.05, 1.14, LID * 0.85, 1.0], [0.3, 1.17, SOCKET.lerp(FACE, 0.35), 0.0],
			[0.65, 1.16, SOCKET.lerp(FACE, 0.2), 0.0], [1.1, 1.1, SOCKET, 0.0]]
	var nl := ring.size()
	var no := 20
	var base := buf.v.size()
	for o in no + 1:
		var ps := TAU * float(o) / no
		var cp := cos(ps)
		var b0 := (0.5 + 0.42 * cp * cp) if sin(ps) > 0.0 else (0.44 + 0.48 * cp * cp)
		for l in nl:
			var rl: Array = ring[l]
			var b := minf(b0 + float(rl[0]), 1.9)
			var d := Vector3(sin(b) * cp, sin(b) * sin(ps), -cos(b))
			buf.vert(xf * (c + d * r * float(rl[1])), (xf.basis * d).normalized(), Vector2(0.5, 0.5), _wa(rl[2], rl[3]),
					[bone], [1.0])
	for o in no:
		for l in nl - 1:
			var a := base + o * nl + l
			var a2 := a + nl
			buf.tri(a, a + 1, a2 + 1)
			buf.tri(a, a2 + 1, a2)


func _build_mesh() -> void:
	var sk := Buf.new()             # the skin (textured)
	var fc := Buf.new()             # the face (its own painted texture)
	var so := Buf.new()             # solid: teeth, gums, ribs, guts, nails, blades, spit
	var ey := Buf.new()             # its eyes (eyeshine)
	var R := rest_glob
	var one := func(b: int) -> Array: return [[[b], [1.0]]]
	# The body: starved. Hips like a coat hanger, a waist you could close a
	# hand round, a narrow deep chest; the knobs of its spine along the top.
	_tube(sk, B_PELVIS, R[B_PELVIS], [[-0.42, 0.0, 0.0], [-0.36, 0.09, 0.09, 1.2], [-0.24, 0.17, 0.15, 1.3],
			[-0.1, 0.23, 0.18, 1.25], [0.04, 0.22, 0.17, 1.3], [0.2, 0.18, 0.15, 1.25], [0.4, 0.15, 0.13, 1.3],
			[0.6, 0.14, 0.12, 1.25]], 8, -1, B_ABDOMEN, false, 1.0)
	_tube(sk, B_ABDOMEN, R[B_ABDOMEN], [[0.0, 0.14, 0.12, 1.25], [0.14, 0.13, 0.11, 1.35], [0.28, 0.14, 0.115, 1.3],
			[0.42, 0.19, 0.16, 1.3], [0.6, 0.26, 0.21, 1.25]], 8, B_PELVIS, B_CHEST, false, 1.0)
	_tube(sk, B_CHEST, R[B_CHEST], CHEST_RINGS, 8, B_ABDOMEN, B_NECK0, false, 1.0)
	# The neck: long, thin, all tendon, the spine knobbed down the back of it.
	_tube(sk, B_NECK0, R[B_NECK0], [[0.0, 0.07, 0.07], [0.1, 0.058, 0.062, 1.35], [0.22, 0.052, 0.056],
			[0.34, 0.05, 0.054, 1.35], [0.5, 0.048, 0.052, 1.2]], 6, B_CHEST, B_NECK1, false, 0.8)
	_tube(sk, B_NECK1, R[B_NECK1], [[0.0, 0.048, 0.052, 1.2], [0.14, 0.046, 0.05], [0.28, 0.047, 0.05, 1.35],
			[0.5, 0.05, 0.052]], 6, B_NECK0, B_HEAD, false, 0.8)
	# Every rib, through the skin; a breastbone down the middle.
	var cx: Transform3D = R[B_CHEST]
	for sd in [-1.0, 1.0]:
		for i in 6:
			var v0 := 0.04 + 0.07 * i
			var pts := []
			for j in 9:
				var u := j / 8.0
				var ph := lerpf(0.35, 2.8, u)               # from by its spine, round, to its breastbone
				var vv := v0 - 0.09 * u                     # (sloping back as they come round)
				var r2 := _ring_r(CHEST_RINGS, maxf(vv, 0.0)) + Vector2(0.01, 0.01)
				pts.append(cx * Vector3(sd * sin(ph) * r2.x, vv, cos(ph) * r2.y))
			_strand(so, pts, [0.013, 0.016, 0.017, 0.017, 0.016, 0.015, 0.014, 0.012, 0.01], [_wa(SKIN_LIT * 0.8, 0.7)],
					one.call(B_CHEST), 4)
	var stern := []
	for j in 6:
		var vv := -0.04 + 0.08 * j
		stern.append(cx * Vector3(0.0, vv, -(_ring_r(CHEST_RINGS, maxf(vv, 0.0)).y + 0.006)))
	_strand(so, stern, [0.018], [_wa(SKIN_LIT * 0.75, 0.6)], one.call(B_CHEST), 4)
	# Spurs of bone out of its shoulders.
	for sd in [-1.0, 1.0]:
		for sp in [[Vector3(0.24, 0.44, 0.1), Vector3(0.36, 0.24, 0.36), 0.035], [Vector3(0.2, 0.3, 0.14), Vector3(0.28, 0.1, 0.32), 0.026]]:
			var a: Vector3 = sp[0]
			var b: Vector3 = sp[1]
			var m := a.lerp(b, 0.5) + Vector3(0.0, 0.0, 0.03)
			_strand(so, [cx * Vector3(a.x * sd, a.y, a.z), cx * Vector3(m.x * sd, m.y, m.z), cx * Vector3(b.x * sd, b.y, b.z)],
					[sp[2], float(sp[2]) * 0.5, 0.0], [_wa(SKIN_BACK, 0.4), _wa(BONE * 0.45, 0.8), _wa(BONE * 0.6, 1.0)],
					one.call(B_CHEST), 4)
	# Its belly split open, its guts hanging out of it in loops, one torn end.
	var ax: Transform3D = R[B_ABDOMEN]
	_blob(so, B_ABDOMEN, ax, Vector3(0, 0.24, -0.095), Vector3(0.085, 0.17, 0.035), _wa(GUT * 0.35, 1.0), 4, 8)
	_blob(so, B_ABDOMEN, ax, Vector3(0, 0.24, -0.112), Vector3(0.055, 0.13, 0.02), _wa(RAW * 0.45, 1.0), 3, 6)
	for lp in [[Vector3(-0.04, 0.14, -0.11), Vector3(0.05, 0.3, -0.11), 0.32], [Vector3(0.03, 0.18, -0.11), Vector3(-0.05, 0.36, -0.11), 0.2],
			[Vector3(-0.02, 0.27, -0.11), Vector3(0.04, 0.4, -0.11), 0.44]]:
		var pts := []
		for j in 13:
			var u := j / 12.0
			var p: Vector3 = (lp[0] as Vector3).lerp(lp[1], u)
			p.z -= float(lp[2]) * sin(PI * u)
			p.x += 0.045 * sin(u * 9.0 + float(lp[2]) * 10.0)
			pts.append(ax * p)
		_strand(so, pts, [0.026], [_wa(GUT, 0.9)], one.call(B_ABDOMEN), 5)
	var tail := []
	var tail_r := []
	for j in 9:
		var u := j / 8.0
		tail.append(ax * Vector3(0.02 + 0.035 * sin(u * 5.0), 0.33 + 0.06 * u, -0.11 - 0.52 * u))
		tail_r.append(lerpf(0.024, 0.012, u) if j < 8 else 0.0)
	_strand(so, tail, tail_r, [_wa(GUT * 0.85, 0.9)], one.call(B_ABDOMEN), 5)

	# THE HEAD: a man's, upside down (_head). (hl: his head's frame, life size.)
	var hx: Transform3D = R[B_HEAD]
	var hl := hx * Transform3D(Basis.from_scale(Vector3.ONE * HS), Vector3.ZERO)
	_head(fc, hx)
	# His eyes, wide open, sunk in their sockets, staring (a little cross-eyed:
	# at the lens); his eyelids; his ears.
	for sd in [-1.0, 1.0]:
		var ex: float = 0.032 * sd
		var surf := _head_pt(0.115, asin(ex / _prof(0.115).x))
		var c := Vector3(ex, 0.115, surf.z - 0.0085 + 0.0125)
		_eyeball(ey, B_HEAD, hl, c, 0.0125, 0.07 * sd, 4400 + int(sd))
		_lids(so, B_HEAD, hl, c, 0.0125)
		var ear := Vector3((_prof(0.106).x + 0.004) * sd, 0.106, 0.014)
		_blob(so, B_HEAD, hl, ear, Vector3(0.006, 0.028, 0.015), _wa(FACE.lerp(LIVOR, 0.4) * 0.6, 0.0), 4, 8)
		_blob(so, B_HEAD, hl, ear + Vector3(0.006 * sd, -0.002, -0.001), Vector3(0.003, 0.017, 0.009), _wa(SOCKET * 0.6, 0.5), 3, 6)
	# His teeth: ordinary, yellow, a few gone grey; the gums; his tongue.
	_teeth(so, B_HEAD, hl, Vector3(0, 0.058, -0.053), 0.026, 0.03, 10, -1.0, 0.009, 0.013, 101, 70.0, 0.62, 0.46, 0.1)
	_teeth(so, B_JAW, hl, Vector3(0, 0.037, -0.05), 0.023, 0.028, 10, 1.0, 0.007, 0.01, 303, 70.0, 0.48, 0.42, 0.1)
	_arc(so, B_HEAD, hl, Vector3(0, 0.059, -0.053), 0.027, 0.031, 74.0, 0.0055, _wa(Color(0.4, 0.22, 0.24), 1.0))
	_arc(so, B_JAW, hl, Vector3(0, 0.036, -0.05), 0.024, 0.029, 74.0, 0.0055, _wa(Color(0.4, 0.22, 0.24), 1.0))
	_blob(so, B_JAW, hl, Vector3(0, 0.031, -0.04), Vector3(0.021, 0.008, 0.03), _wa(Color(0.2, 0.1, 0.12), 1.0), 3, 6)
	# Inside his mouth: from his palate to his jaw, round the back (his
	# throat), skinned to both, so it stretches as the jaw drops: a black hole.
	var rows := []
	var row_bw := []
	var row_c := []
	for j in 6:
		var w := j / 5.0
		var row := []
		for i in 11:
			var a := deg_to_rad(lerpf(40.0, 320.0, i / 10.0))
			row.append(hl * Vector3(sin(a) * 0.04, lerpf(0.062, 0.032, w), -0.04 - cos(a) * 0.045))
		rows.append(row)
		row_bw.append([[B_HEAD, B_JAW], [1.0 - w, w]])
		row_c.append(_wa((RAW * 0.14).lerp(PUPIL, sin(PI * w)), 1.0 if w < 0.15 or w > 0.85 else 0.0))
	_sheet(so, rows, row_c, row_bw, hl * Vector3(0, MOUTH_V, -0.3))
	# Spit strung between his lips (it stretches as he opens).
	for x in [0.013]:
		var zl := _head_pt(MOUTH_V, asin(x / _prof(MOUTH_V).x)).z + 0.004
		var pts := []
		var bw := []
		for j in 6:
			var u := j / 5.0
			pts.append(hl * Vector3(x, lerpf(0.0485, 0.0455, u), zl))
			bw.append([[B_HEAD, B_JAW], [1.0 - u, u]])
		_strand(so, pts, [0.0016, 0.0009, 0.0006, 0.0006, 0.0009, 0.0016], [_wa(Color(0.5, 0.46, 0.42), 1.0)], bw, 3)
	# Blood hanging in a string off his hair (where his nosebleed runs to).
	var dz := _head_pt(0.2, asin(-0.007 / _prof(0.2).x)).z - 0.002
	var drip := []
	for j in 7:
		var u := j / 6.0
		drip.append(hl * Vector3(-0.007 + 0.002 * sin(u * 5.0), 0.2 + 0.11 * u, dz - 0.003 * u))
	_strand(so, drip, [0.0016, 0.0011, 0.0009, 0.0008, 0.0008, 0.0011, 0.0022], [_wa(BLOOD, 1.0)], one.call(B_HEAD), 3)

	# The limbs.
	for k in N_LIMBS:
		var lim: Dictionary = LIMBS[k >> 1]
		var sd := _side(k)
		var lens: Array = lim.len
		var rr: Array = lim.r
		var bu := B_LIMB0 + k * 3
		var l1: float = lens[0]
		var l2: float = lens[1]
		var lt: float = lens[2]
		var r0: float = rr[0]
		var rk: float = rr[1]
		var rw: float = rr[2]
		# (from inside its body: the shoulder, the hip; a knob of bone at the
		# elbow or knee; the wrist)
		_tube(sk, bu, R[bu], [[-0.2, r0 * 1.5, r0 * 1.5], [-0.08, r0 * 1.3, r0 * 1.3], [0.03, r0 * 1.05, r0 * 1.05],
				[l1 * 0.5, r0 * 0.78, r0 * 0.78], [l1 - 0.08, rk * 1.05, rk * 1.05], [l1 - 0.025, rk * 1.45, rk * 1.35],
				[l1, rk, rk]], 5, int(lim.root), bu + 1)
		var dark := Color.WHITE if lim.hand else Color(0.5, 0.5, 0.5)
		_tube(sk, bu + 1, R[bu + 1], [[0.0, rk, rk], [0.05, rk * 1.35, rk * 1.3], [0.14, rk * 0.95, rk * 0.95],
				[l2 * 0.6, rk * 0.78, rk * 0.78, 1.0, Color.WHITE.lerp(dark, 0.5)], [l2 - 0.04, rw, rw, 1.0, dark],
				[l2, rw * 1.15, rw * 1.1, 1.0, dark]], 5, bu, bu + 2)
		if lim.hand:
			# A long hand: the palm flat on the wall (its local Z the back of
			# the hand), five fingers far too long, knuckled, black-nailed,
			# curling into the wall.
			var hr: Transform3D = R[bu + 2]
			_tube(sk, bu + 2, hr, [[0.0, rw, rw * 0.8], [0.05, rw * 1.7, rw * 0.7], [0.13, rw * 1.9, rw * 0.6]], 5, bu + 1)
			var fx := [-0.062, -0.034, -0.008, 0.018, 0.044]
			var fy := [0.04, 0.13, 0.135, 0.13, 0.12]
			var fl := [0.2, 0.34, 0.4, 0.37, 0.29]
			var fa := [1.0, 0.22, 0.07, -0.08, -0.24]
			for f in 5:
				var sp: float = float(fa[f]) * -sd
				var pos := Vector3(float(fx[f]) * -sd, fy[f], 0.0)
				var d0 := Vector3(sin(sp), cos(sp), 0.0)
				var L: float = fl[f]
				var curl := 0.1
				var pts := [hr * pos]
				var rad := [0.013]
				var cols := [_wa(SKIN, 0.4)]
				for s in 3:
					curl += [0.25, 0.42, 0.5][s]
					var dir := d0 * cos(curl) + Vector3(0, 0, -1) * sin(curl)
					var seg: float = L * [0.42, 0.33, 0.25][s]
					pts.append(hr * (pos + dir * seg * 0.5))
					rad.append([0.0105, 0.009, 0.0075][s])
					cols.append(_wa(NAIL, 0.9) if s == 2 else _wa(SKIN, 0.4))
					pos += dir * seg
					pts.append(hr * pos)
					rad.append([0.0135, 0.0115, 0.0][s])
					cols.append(_wa(NAIL, 0.9) if s == 2 else _wa(SKIN_LIT * 0.8, 0.5))
				_strand(so, pts, rad, cols, one.call(bu + 2), 4)
		else:
			# A spur past the knee; the leg narrowing into a long black blade,
			# curved, the point bare bone.
			var ux: Transform3D = R[bu]
			_strand(so, [ux * Vector3(0, l1 - 0.07, 0.0), ux * Vector3(0, l1 + 0.05, 0.03), ux * Vector3(0, l1 + 0.18, 0.075)],
					[0.024, 0.013, 0.0], [_wa(SKIN_BACK, 0.4), _wa(NAIL, 0.8), _wa(BONE * 0.5, 1.0)], one.call(bu), 4)
			var bx: Transform3D = R[bu + 2]
			var L := lt * 1.45
			var pts := []
			var bw := []
			for j in 7:
				var u := j / 6.0
				pts.append(bx * Vector3(0, u * L, 0.06 * sin(PI * u * 0.85)))
				bw.append([[bu + 2, bu + 1], [0.5, 0.5]] if j == 0 else [[bu + 2], [1.0]])
			_strand(so, pts, [rw * 1.1, rw * 0.95, rw * 0.78, rw * 0.6, rw * 0.42, rw * 0.22, 0.0],
					[_wa(SKIN_BACK, 0.4), _wa(SKIN_BACK * 0.7, 0.6), _wa(NAIL, 0.8), _wa(NAIL, 0.9), _wa(NAIL, 1.0),
					_wa(BONE * 0.45, 1.0), _wa(BONE * 0.6, 1.0)], bw, 5)
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sk.arrays())
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, fc.arrays())
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, so.arrays())
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ey.arrays())
	var skin_mat := _material(_skin_texture())
	skin_mat.set_shader_parameter("tint", Color(0.85, 0.83, 0.84))
	skin_mat.set_shader_parameter("wet_floor", 0.1)
	am.surface_set_material(0, skin_mat)
	var face_mat := _material(_face_texture())
	face_mat.set_shader_parameter("tint", Color(0.9, 0.88, 0.88))
	face_mat.set_shader_parameter("wet_floor", 0.1)
	am.surface_set_material(1, face_mat)
	var solid_mat := _material(world._white)
	solid_mat.set_shader_parameter("wet", 1.3)
	solid_mat.set_shader_parameter("gloss", 60.0)
	solid_mat.set_shader_parameter("wet_floor", 1.0)
	am.surface_set_material(2, solid_mat)
	var eye_mat := _material(world._white)
	eye_mat.set_shader_parameter("wet", 1.6)
	eye_mat.set_shader_parameter("gloss", 90.0)
	eye_mat.set_shader_parameter("wet_floor", 1.0)
	eye_mat.set_shader_parameter("shine", 0.35)
	am.surface_set_material(3, eye_mat)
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


## How far its jaw hangs open at t (0 shut .. 1.25 unhinged). Still, slack,
## working slowly, snapping shut on each twitch and falling open again; it
## gapes as it lurches and all through the chase, the teeth chattering; on
## him, working; held over the lens; and into the lens it drops, and drops.
func jaw_open(t: float) -> float:
	var o := 0.3 + 0.1 * sin(t * 0.8) + 0.04 * sin(t * 2.9)
	for tw in TWITCH:
		var d: float = t - tw
		if d > 0.0 and d < 1.5:
			o -= 0.3 * exp(-d * 3.5) * (1.0 - exp(-d * 30.0))
	var chase := smoothstep(17.9, 18.3, t) * (1.0 - smoothstep(37.9, 38.8, t))
	o = lerpf(o, 0.9 + 0.15 * sin(t * 4.7) + 0.035 * sin(t * 43.0), chase)
	# (the burst: wide)
	o += 0.3 * exp(-pow((t - TapeWorld.T_BURST - 0.1) / 0.35, 2.0))
	var floor_k := smoothstep(38.4, 39.0, t)
	o = lerpf(o, 0.55 + 0.15 * sin(t * 2.1) + 0.03 * sin(t * 37.0), floor_k * (1.0 - smoothstep(42.6, 43.0, t)))
	o = lerpf(o, 0.35, smoothstep(42.6, 43.0, t))
	o = lerpf(o, 1.22, smoothstep(44.7, 45.9, t))
	return clampf(o, 0.0, 1.25)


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
		# (and then, holding there, it tilts its head: curious)
		want = want.rotated(f, float(hs.get("tilt", 0.0)))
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
	var jo := jaw_open(t)
	pose_glob[B_JAW] = pose_glob[B_HEAD] * Transform3D(Basis(Vector3.RIGHT, JAW_ROT * jo), JAW_HINGE + Vector3(0.0, JAW_DROP * jo, 0.0))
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

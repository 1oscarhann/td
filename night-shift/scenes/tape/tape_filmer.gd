class_name TapeFilmer
extends Node3D
## THE TAPE: the worker behind the camera. He's filming himself, a few
## minutes from now: the camcorder at his face in his right hand, the torch in
## his left. On tape you see him only in pieces, when the camera catches them:
##  - his left arm and hand holding the torch beside the camera (the dark
##    polo's long sleeve, the yellow hi-vis stripe round it, the cuff);
##  - his chest, legs and boots when the camera swings down while he runs;
##  - on the floor (after he trips): his arm out, his hand, dragged away.
## Low-poly boxes in his colours (from art/player/player.png), lit only by
## the torch. Every part is posed straight from tape time (no state).

const C_HAIR := Color8(42, 33, 29)
const C_POLO := Color8(48, 64, 72)
const C_POLO_DARK := Color8(34, 46, 54)
const C_STRIPE := Color8(228, 204, 70)      # (hi-vis: a touch brighter than the sprite, it catches the torch)
const C_SKIN := Color8(134, 102, 82)
const C_SKIN_DARK := Color8(98, 72, 58)
const C_TROUSERS := Color8(30, 33, 38)
const C_BOOTS := Color8(20, 22, 26)
const C_BADGE := Color8(196, 196, 182)
const C_TORCH := Color(0.11, 0.11, 0.12)

const UPPER := 0.31
const FORE := 0.29
const THIGH := 0.46
const SHIN := 0.45
## Joints on his body (body space: -Z is where he faces, the floor at y=0).
const SHOULDER_L := Vector3(-0.21, 1.45, 0.02)
const SHOULDER_R := Vector3(0.21, 1.45, 0.02)
const HIP_L := Vector3(-0.1, 0.93, 0.0)
const HIP_R := Vector3(0.1, 0.93, 0.0)
## Where the light comes out of the torch (hand space).
const TORCH_TIP := Vector3(0.0, 0.01, -0.2)

var world = null                       # the TapeWorld (its materials)
var arm_l := {}
var arm_r := {}
var leg_l := {}
var leg_r := {}
var torso: Node3D
var head: Node3D
var torch_model: Node3D


func build(w) -> void:
	world = w
	name = "Filmer"
	arm_l = _arm(true)
	arm_r = _arm(false)
	leg_l = _leg()
	leg_r = _leg()
	torso = Node3D.new()
	add_child(torso)
	var polo: Material = world._flat(C_POLO)
	world._box(torso, Vector3(0, 1.19, 0), Vector3(0.44, 0.56, 0.24), polo)
	world._box(torso, Vector3(0, 1.2, 0), Vector3(0.452, 0.06, 0.252), world._flat(C_STRIPE))
	world._box(torso, Vector3(-0.1, 1.33, -0.123), Vector3(0.05, 0.05, 0.01), world._flat(C_BADGE))
	world._box(torso, Vector3(0, 1.46, -0.02), Vector3(0.24, 0.04, 0.2), world._flat(C_POLO_DARK))
	world._box(torso, Vector3(0, 0.9, 0), Vector3(0.45, 0.05, 0.25), world._flat(C_POLO_DARK))
	world._box(torso, Vector3(0, 0.86, 0), Vector3(0.4, 0.14, 0.22), world._flat(C_TROUSERS))
	# His head: only ever seen once he's on the floor (it's where the camera
	# is the rest of the time).
	head = Node3D.new()
	add_child(head)
	var skin: Material = world._flat(C_SKIN)
	var hair: Material = world._flat(C_HAIR)
	world._box(head, Vector3(0, 0, 0), Vector3(0.19, 0.23, 0.21), skin)
	world._box(head, Vector3(0, 0.02, 0.07), Vector3(0.205, 0.22, 0.08), hair)
	world._box(head, Vector3(0, 0.12, 0.0), Vector3(0.205, 0.05, 0.225), hair)
	head.visible = false


## An arm: upper (the sleeve), fore (the sleeve, the stripe, the cuff), hand.
## The left hand holds the torch.
func _arm(left: bool) -> Dictionary:
	var polo: Material = world._flat(C_POLO)
	var skin: Material = world._flat(C_SKIN)
	var skin_d: Material = world._flat(C_SKIN_DARK)
	var upper := Node3D.new()
	add_child(upper)
	world._box(upper, Vector3(0, 0, -UPPER * 0.5), Vector3(0.105, 0.105, UPPER + 0.03), polo)
	var fore := Node3D.new()
	add_child(fore)
	world._box(fore, Vector3(0, 0, -FORE * 0.5), Vector3(0.092, 0.092, FORE + 0.01), polo)
	world._box(fore, Vector3(0, 0, -0.085), Vector3(0.099, 0.099, 0.05), world._flat(C_STRIPE))
	world._box(fore, Vector3(0, 0, -FORE + 0.012), Vector3(0.096, 0.096, 0.024), world._flat(C_POLO_DARK))
	var hand := Node3D.new()
	add_child(hand)
	if left:
		# The hand round the torch: palm, four fingers wrapped over, the thumb.
		world._box(hand, Vector3(-0.012, -0.004, -0.035), Vector3(0.03, 0.075, 0.095), skin)
		for k in 4:
			world._box(hand, Vector3(0.018, 0.0, -0.075 + k * 0.024), Vector3(0.026, 0.052, 0.02), skin_d if k % 2 else skin)
		world._box(hand, Vector3(-0.004, 0.032, -0.06), Vector3(0.022, 0.02, 0.05), skin, Vector3(0, 20, 0))
		torch_model = Node3D.new()
		hand.add_child(torch_model)
		var body: Material = world._flat(C_TORCH)
		world._cyl(torch_model, Vector3(0, 0.0, -0.05), 0.021, 0.021, 0.22, body, Vector3(90, 0, 0), 6)
		world._cyl(torch_model, Vector3(0, 0.0, -0.175), 0.034, 0.024, 0.05, body, Vector3(90, 0, 0), 6)
		world._cyl(torch_model, Vector3(0, 0.0, -0.2), 0.03, 0.03, 0.006, world._flat(Color(1.0, 0.93, 0.75)), Vector3(90, 0, 0), 6)
	else:
		# The hand under the camcorder's grip.
		world._box(hand, Vector3(0, -0.01, -0.04), Vector3(0.085, 0.035, 0.1), skin)
	return {"upper": upper, "fore": fore, "hand": hand}


func _leg() -> Dictionary:
	var trou: Material = world._flat(C_TROUSERS)
	var thigh := Node3D.new()
	add_child(thigh)
	world._box(thigh, Vector3(0, 0, -THIGH * 0.5), Vector3(0.15, 0.16, THIGH + 0.04), trou)
	var shin := Node3D.new()
	add_child(shin)
	world._box(shin, Vector3(0, 0, -SHIN * 0.5), Vector3(0.13, 0.14, SHIN + 0.02), trou)
	var boot := Node3D.new()
	add_child(boot)
	world._box(boot, Vector3(0, -0.04, -0.06), Vector3(0.13, 0.1, 0.28), world._flat(C_BOOTS))
	world._box(boot, Vector3(0, -0.085, -0.06), Vector3(0.135, 0.02, 0.29), world._flat(Color8(12, 12, 14)))
	return {"thigh": thigh, "shin": shin, "boot": boot}


## A segment node from joint a to joint b: its -Z runs a -> b.
static func _seg(n: Node3D, a: Vector3, b: Vector3, up_hint: Vector3) -> void:
	var d := b - a
	if d.length() < 0.0001:
		return
	var up := up_hint
	if absf(d.normalized().dot(up.normalized())) > 0.97:
		up = Vector3.FORWARD if absf(d.normalized().dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	n.global_transform = Transform3D(Basis.looking_at(d, up), a)


## Two-bone IK: the elbow for a shoulder, a wrist and a pole (a point the
## elbow bends towards). Returns [elbow, wrist] (the wrist pulled in if it's
## out of reach).
static func ik2(s: Vector3, w: Vector3, a: float, b: float, pole: Vector3) -> Array:
	var v := w - s
	var d := clampf(v.length(), 0.02, a + b - 0.002)
	var u := v.normalized() if v.length() > 0.0001 else Vector3.FORWARD
	var wrist := s + u * d
	var p := pole - s
	var perp := (p - u * p.dot(u))
	if perp.length() < 0.0001:
		perp = u.cross(Vector3.RIGHT)
	perp = perp.normalized()
	var ca := clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
	var elbow := s + u * a * ca + perp * a * sqrt(1.0 - ca * ca)
	return [elbow, wrist]


## An arm from the shoulder to a wrist, the hand turned to `hand_basis`.
func pose_arm(arm: Dictionary, shoulder: Vector3, wrist: Vector3, pole: Vector3, hand_basis: Basis) -> void:
	var r := ik2(shoulder, wrist, UPPER, FORE, pole)
	var elbow: Vector3 = r[0]
	var wr: Vector3 = r[1]
	var side := (pole - shoulder).normalized()
	_seg(arm.upper, shoulder, elbow, side)
	_seg(arm.fore, elbow, wr, side)
	(arm.hand as Node3D).global_transform = Transform3D(hand_basis, wr)


## On his feet: body (where he stands), the camera (his right hand's at it),
## the torch hand's wrist and its aim, and the step cycle (`phase` in radians,
## `amp` 0 standing .. 1 a full run stride).
func pose_standing(body: Transform3D, cam: Transform3D, torch_wrist: Vector3, torch_basis: Basis, phase: float, amp: float, walk: float) -> void:
	head.visible = false
	torso.global_transform = body
	var bx := body.basis.x
	var by := body.basis.y
	var bz := body.basis.z
	var sl := body * SHOULDER_L
	var sr := body * SHOULDER_R
	pose_arm(arm_l, sl, torch_wrist, sl - by * 0.6 - bx * 0.35 + bz * 0.1, torch_basis)
	# His right hand under the camcorder (below and behind the lens), the
	# elbow out to the side and back: never in front of the lens.
	var grip := cam * Vector3(0.06, -0.07, 0.16)
	pose_arm(arm_r, sr, grip, sr + bx * 0.45 - by * 0.15 + bz * 0.35, cam.basis)
	for k in 2:
		var leg: Dictionary = leg_l if k == 0 else leg_r
		var hip := body * (HIP_L if k == 0 else HIP_R)
		var ph := phase + (0.0 if k == 0 else PI)
		var swing := deg_to_rad(lerpf(24.0, 44.0, amp) * walk) * sin(ph)
		var knee := deg_to_rad((lerpf(10.0, 30.0, amp) + lerpf(34.0, 85.0, amp) * maxf(0.0, sin(ph - 1.3))) * walk + 4.0)
		var down := -by
		var thigh_dir := down.rotated(bx, swing)
		var kn := hip + thigh_dir * THIGH
		var shin_dir := thigh_dir.rotated(bx, -knee)
		var ankle := kn + shin_dir * SHIN
		_seg(leg.thigh, hip, kn, -bz)
		_seg(leg.shin, kn, ankle, -bz)
		var flat := Basis(bx, by, bz).rotated(bx, swing * 0.4 - knee * 0.25)
		(leg.boot as Node3D).global_transform = Transform3D(flat, ankle)


## The torch's light (the hand holding it, or wherever it fell).
func torch_tip_xform() -> Transform3D:
	var h: Transform3D = (arm_l.hand as Node3D).global_transform
	return Transform3D(h.basis, h * TORCH_TIP)

class_name WarmEnding
extends Node
## The ending, "it takes the torch" (Build 0.5; redrawn in art pass 2). About
## 25 s, then a hard cut to the credits. Started by descent.gd at the ending
## trigger (F3 key 7).
##
##   0        he stops. Your input does nothing. His heartbeat and his
##            breathing, loud.
##   0-6      the torch arm moves on its own, in jerks; the beam drags down the
##            wall to his feet; the camera pushes in, and at 5 s it dissolves
##            into the close-up.
##   6-9.8    LEGS. The floor's grown up over his boots; blood runs down his
##            shins into a pool that spreads. The light climbs him.
##   9.8-14   BODY. All of him, grown into the wall: flesh over his shoulders
##            and sides, his chest opened, the ribs splayed, the badge. The
##            light climbs to his face. His own arm is holding it.
##   14-20    FACE. Alive: wet eyes moving, the jaw working. W types "its",
##            slowly, gets it wrong, puts it right; T finishes it all at once:
##            "warm down here".
##   20-22.5  BODY. His hand shakes, the fingers open, the torch drops,
##            clatters, rolls up against his boot and lies pointing at his
##            chest.
##   22.5-25  BADGE. His name. The flesh closes over it.
##   24       the heartbeat stops. 1 s of nothing. HARD CUT to the credits.
##
## The close-up is drawn at the game's own resolution: a 640x360 canvas, 1
## texel = 1 screen pixel, never scaled. It CUTS between drawings framed
## differently (tools/gen_ending.py), it never zooms. Lit by nothing but the
## torch: Light2Ds through the normal and specular maps, quantised by a light()
## shader into 4 flat bands (no dither, no gradient) and a hard wet highlight.

signal finished

const ART := "res://art/ending/"
const CREDITS := "res://scenes/title/credits.tscn"
const LENGTH := 25.0
const HEART_STOP := 24.0
const CUT_AT := 25.0
const DISSOLVE := Vector2(4.9, 5.9)
## The shot list: [name, from]. Cuts, never zooms.
const SHOTS := [["legs", 0.0], ["body", 9.8], ["face", 14.0], ["body", 20.0], ["badge", 22.5]]
const BADGE_READ := 0.6                     # s on the badge before the flesh moves
const BEAM_COLOR := Color(0.86, 0.93, 1.0)  # cold white (the flesh is warm)
const AMBIENT := Color(0.15, 0.065, 0.075)  # the close-up's dark (CanvasModulate)
const GRAVITY := 1300.0                     # px/s^2 at body-shot scale (~170 px a metre)
## The close-up's light. Each light: its texture (the cone, the spill) x its
## energy x N.L off the normal map, stepped into flat bands. A hard wet
## highlight where the specular map says wet, only where it's already lit.
const LIGHT_SHADER := """
shader_type canvas_item;
uniform vec3 steps = vec3(0.10, 0.32, 0.62);
uniform vec4 bands = vec4(0.0, 0.34, 0.68, 1.0);
uniform float gain = 1.3;
uniform float wet = 0.75;
void light() {
	vec3 l = normalize(LIGHT_POSITION - LIGHT_VERTEX);
	float ndl = max(dot(NORMAL, l), 0.0);
	float fall = max(LIGHT_COLOR.r, max(LIGHT_COLOR.g, LIGHT_COLOR.b)) * LIGHT_COLOR.a;
	float v = fall * LIGHT_ENERGY * ndl;
	float b = v < steps.x ? bands.x : (v < steps.y ? bands.y : (v < steps.z ? bands.z : bands.w));
	vec3 tint = LIGHT_COLOR.rgb / max(max(LIGHT_COLOR.r, max(LIGHT_COLOR.g, LIGHT_COLOR.b)), 0.0001);
	vec3 c = COLOR.rgb * tint * b * gain;
	vec3 h = normalize(l + vec3(0.0, 0.0, 1.0));
	float s = pow(max(dot(NORMAL, h), 0.0), 4.0 + SPECULAR_SHININESS.a * 90.0);
	if (b >= bands.z && s > 0.5) {
		c += SPECULAR_SHININESS.rgb * tint * wet;
	}
	LIGHT = vec4(c, 1.0);
}
"""

var t := 0.0
var level
var player
var life
var cut_done := false
var _layer: CanvasLayer
var _vp: SubViewport             # the close-up: 640x360, 1 texel = 1 px
var _view: TextureRect           # ...shown 1:1
var _black: ColorRect
var _root: Node2D                # all the shots (moved a whole px on a heartbeat)
var _lit: ShaderMaterial         # the banded light, on everything in the close-up
var _layout: Dictionary
var _shots := {}                 # name -> Node2D
var _shot := ""
var _parts := {}                 # name -> Sprite2D
var _upper: Sprite2D
var _fore: Sprite2D
var _hand: Sprite2D
var _torch: Sprite2D
var _beam: PointLight2D          # the cone, from the lens
var _spot: PointLight2D          # the spill: lit from the lens, landing where it's aimed
var _glow: Sprite2D
var _drips := {}                 # shot -> Array[GPUParticles2D]
var _splash: GPUParticles2D
var _rng := RandomNumberGenerator.new()
var _world_a0 := 0.0
var _jerk := 0.0
var _jerk_v := 0.0
var _jerk_t := 0.0
var _beat_t := 0.0
var _beats := 0
var _breath_phase := -1
var _aim := 0.0                  # the beam's angle
var _lens := Vector2.ZERO        # where the light comes from (shot px)
var _hit := Vector2.ZERO         # where it lands (shot px)
var _light_h := 60.0
# The dropped torch (body-shot px): falling, bouncing, rolling, resting.
var _drop := {"on": false, "pos": Vector2.ZERO, "vel": Vector2.ZERO, "rot": 0.0, "spin": 0.0, "bounces": 0, "rest": false}
var _frames_used := {}           # part -> {frame: true} (the test counts them)
var _said := false
var _jaw_hold := -1.0
var _last_jaw := -1


func setup(lv, p) -> void:
	level = lv
	player = p
	life = lv.zone4.life if lv != null and lv.get("zone4") != null and lv.zone4 != null else null
	_rng.seed = 4004


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_layout = JSON.parse_string(FileAccess.get_file_as_string(ART + "layout.json"))
	if life != null:
		life.set_meta("ending", true)
	if player != null:
		player.input_locked = true
		player.velocity = Vector2.ZERO
		var torch = player.torch
		torch.set_available(true)
		torch.set_on(true, false)
		torch.takeover_lag = 0.0
		torch.takeover = 1.0
		_world_a0 = torch.global_rotation
		torch.takeover_dir = Vector2.from_angle(_world_a0)
	if level != null and level.get("voice") != null and level.voice != null:
		level.voice.set_process(false)       # nothing else gets said now
	if player != null:
		Narrator.hush()                      # ...and nothing still on screen
		player.zoom_mods["snap"] = 1.0       # whole-number zooms only from here
	_build_closeup()


# ------------------------------------------------------------------ building

func _part(name: String) -> Dictionary:
	return _layout.parts.get(name, {})


func _sv(name: String, key: String) -> Vector2:
	var a: Array = _layout.shots[name][key]
	return Vector2(a[0], a[1])


func _sprite(name: String, parent: Node) -> Sprite2D:
	var d := _part(name)
	var s := Sprite2D.new()
	s.name = name
	s.texture = load(ART + name + ".tres")
	s.centered = false
	s.hframes = int(d.get("frames", 1))
	s.position = Vector2(d.pos[0], d.pos[1])
	if d.has("pivot"):
		s.offset = -Vector2(d.pivot[0], d.pivot[1])
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.material = _lit
	parent.add_child(s)
	_parts[name] = s
	return s


func _build_closeup() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 4
	add_child(_layer)
	_black = ColorRect.new()
	_black.color = Color(0, 0, 0, 0)
	_black.size = Vector2(640, 360)
	_layer.add_child(_black)
	_vp = SubViewport.new()
	_vp.name = "CloseUp"
	_vp.size = Vector2i(640, 360)
	_vp.disable_3d = true
	_vp.transparent_bg = false
	_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_vp.snap_2d_transforms_to_pixel = true
	_vp.snap_2d_vertices_to_pixel = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	_view = TextureRect.new()
	_view.texture = _vp.get_texture()
	_view.size = Vector2(640, 360)
	_view.stretch_mode = TextureRect.STRETCH_KEEP
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_view.modulate.a = 0.0
	_layer.add_child(_view)
	var sh := Shader.new()
	sh.code = LIGHT_SHADER
	_lit = ShaderMaterial.new()
	_lit.shader = sh
	# Black behind everything (the heartbeat moves the picture a pixel).
	var back := ColorRect.new()
	back.color = Color.BLACK
	back.position = Vector2(-8, -8)
	back.size = Vector2(656, 376)
	var um := CanvasItemMaterial.new()
	um.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	back.material = um
	_vp.add_child(back)
	# Nothing but the torch: a near-black, blood-dark ambient.
	var cm := CanvasModulate.new()
	cm.color = AMBIENT
	_vp.add_child(cm)
	_root = Node2D.new()
	_root.name = "Shots"
	_vp.add_child(_root)
	for n in ["legs", "body", "face", "badge"]:
		var s := Node2D.new()
		s.name = n
		s.visible = false
		_root.add_child(s)
		_shots[n] = s
		_drips[n] = []
	# LEGS: the floor up over his boots, the pool spreading.
	_sprite("legs", _shots.legs)
	_sprite("pool_legs", _shots.legs)
	# BODY: him; the pool; his arm, out of the flesh over his shoulder.
	_sprite("body", _shots.body)
	_sprite("pool_body", _shots.body)
	_upper = _sprite("arm_upper", _shots.body)
	_sprite("body_cap", _shots.body)
	_fore = _sprite("arm_fore", _shots.body)
	_torch = _sprite("torch", _shots.body)      # under the fingers
	_hand = _sprite("hand", _shots.body)
	# FACE: the eyes and the jaw are crops of the face, laid over it.
	_sprite("face", _shots.face)
	_sprite("eyes", _shots.face)
	_sprite("jaw", _shots.face)
	# BADGE.
	_sprite("badge_shot", _shots.badge)
	_sprite("badge_cover", _shots.badge)
	# Blood: it never stops. Drips where the painted runs end.
	var floors := {"legs": 284.0, "body": 334.0, "face": 380.0, "badge": 380.0}
	for n in _shots:
		for d in _layout.shots[n].get("drips", []):
			var life_s := sqrt(2.0 * maxf(20.0, float(floors[n]) - float(d[1])) / 600.0)
			_drips[n].append(_drip_emitter(Vector2(d[0], d[1]), Vector2(d[2], d[3]), int(d[4]), minf(life_s, 1.1), _shots[n]))
	_splash = _drip_emitter(Vector2.ZERO, Vector2(5, 1), 22, 0.55, _shots.body)
	_splash.one_shot = true
	_splash.explosiveness = 1.0
	_splash.emitting = false
	var sm: ParticleProcessMaterial = _splash.process_material
	sm.direction = Vector3(0, -1, 0)
	sm.spread = 70.0
	sm.initial_velocity_min = 60.0
	sm.initial_velocity_max = 150.0
	sm.gravity = Vector3(0, 900, 0)
	_splash.name = "splash"
	# The light: the cone from the lens, and the spill where it lands.
	_beam = PointLight2D.new()
	_beam.name = "beam"
	_beam.texture = load(ART + "beam.png")
	_beam.color = BEAM_COLOR
	_beam.energy = 0.9
	_root.add_child(_beam)
	_spot = PointLight2D.new()
	_spot.name = "spot"
	var sg := GradientTexture2D.new()
	sg.fill = GradientTexture2D.FILL_RADIAL
	sg.fill_from = Vector2(0.5, 0.5)
	sg.fill_to = Vector2(1.0, 0.5)
	sg.width = 256
	sg.height = 200                             # longer along the beam: it lands at a slant
	# A hot core and a long dim tail: the core is where it's aimed, the tail
	# finds the rest of him (the bands step it, the relief breaks the rings).
	var sgr := Gradient.new()
	sgr.set_color(0, Color.WHITE)
	for st in [[0.08, 0.95], [0.16, 0.55], [0.3, 0.3], [0.55, 0.16], [0.85, 0.07]]:
		sgr.add_point(st[0], Color(st[1], st[1], st[1]))
	sgr.set_color(sgr.get_point_count() - 1, Color(0, 0, 0))
	sg.gradient = sgr
	_spot.texture = sg
	_spot.color = BEAM_COLOR
	_spot.energy = 2.4
	_root.add_child(_spot)
	_glow = Sprite2D.new()
	_glow.name = "lens_glow"
	_glow.texture = load(ART + "lens_glow.png")
	_glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var gm := CanvasItemMaterial.new()
	gm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	gm.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_glow.material = gm
	# CanvasModulate darkens even unshaded sprites: undo it, so the lens is the
	# brightest thing on screen (what you follow when it falls).
	_glow.modulate = Color(BEAM_COLOR.r / AMBIENT.r, BEAM_COLOR.g / AMBIENT.g, BEAM_COLOR.b / AMBIENT.b, 0.9)
	_shots.body.add_child(_glow)
	_update_closeup(0.0)


func _drip_emitter(pos: Vector2, extents: Vector2, amount: int, lifetime: float, parent: Node) -> GPUParticles2D:
	var gp := GPUParticles2D.new()
	gp.position = pos
	gp.amount = maxi(1, amount)
	gp.lifetime = lifetime
	gp.texture = load(ART + "drop.tres")
	gp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	gp.material = _lit
	gp.visibility_rect = Rect2(-200, -200, 400, 600)
	gp.local_coords = true
	gp.randomness = 0.6
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(extents.x, extents.y, 0)
	m.direction = Vector3(0, 1, 0)
	m.spread = 4.0
	m.gravity = Vector3(0, 600, 0)
	m.initial_velocity_min = 0.0
	m.initial_velocity_max = 20.0
	m.scale_min = 1.0                              # 1 texel = 1 px: never scaled
	m.scale_max = 1.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.add_point(0.85, Color(1, 1, 1, 1))
	ramp.set_color(ramp.get_point_count() - 1, Color(1, 1, 1, 0))
	var rt := GradientTexture1D.new()
	rt.gradient = ramp
	m.color_ramp = rt
	gp.process_material = m
	parent.add_child(gp)
	return gp


# ------------------------------------------------------------------ the clock

func _process(delta: float) -> void:
	if cut_done:
		return
	t += delta
	_sound(delta)
	if t < DISSOLVE.y + 0.2:
		_update_world(delta)
	_view.modulate.a = smoothstep(DISSOLVE.x, DISSOLVE.y, t)
	_black.color.a = _view.modulate.a
	_update_closeup(delta)
	if t >= CUT_AT:
		_cut()


## 0-6 s, in the game's own view.
func _update_world(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	player.velocity = Vector2.ZERO
	player.input_locked = true
	var torch = player.torch
	var f := float(player.facing)
	# Keyed: up, back to the wall behind him, dragged down it, then his feet.
	var keys := [[0.0, _world_a0], [0.9, Vector2(0.55 * f, -1).angle()], [1.7, Vector2(-1.0 * f, -0.55).angle()],
			[2.8, Vector2(-1.0 * f, 0.4).angle()], [3.9, Vector2(0.35 * f, 1).angle()], [4.8, Vector2(0.06 * f, 1).angle()]]
	var a := _keyed_angle(keys, t)
	torch.takeover = 1.0
	torch.takeover_lag = 0.0
	torch.takeover_dir = Vector2.from_angle(a + _puppet(delta) * 0.6)
	# Pushed in in whole steps (2x, then 3x), snapped, not slid: no smeared pixels.
	player.zoom_mods["snap"] = 1.0 if t < 1.9 else (2.0 if t < 3.9 else 3.0)


func _keyed_angle(keys: Array, at: float) -> float:
	if at <= float(keys[0][0]):
		return float(keys[0][1])
	for i in range(1, keys.size()):
		if at <= float(keys[i][0]):
			var k := (at - float(keys[i - 1][0])) / (float(keys[i][0]) - float(keys[i - 1][0]))
			k = k * k * (3.0 - 2.0 * k)
			return lerp_angle(float(keys[i - 1][1]), float(keys[i][1]), k)
	return float(keys[-1][1])


## Not his arm any more: still for a moment, then yanked, overshooting,
## settling; and a tremor all the time.
func _puppet(delta: float) -> float:
	if delta > 0.0:
		_jerk_t -= delta
		if _jerk_t <= 0.0:
			_jerk_t = _rng.randf_range(0.14, 0.5)
			_jerk_v += _rng.randf_range(-2.6, 2.6)
		_jerk_v += (-_jerk * 140.0 - _jerk_v * 9.0) * delta
		_jerk += _jerk_v * delta
	return _jerk + sin(t * 41.0) * 0.02 + sin(t * 23.0 + 1.0) * 0.016


# ------------------------------------------------------------------ the close-up

func _shot_at(at: float) -> String:
	var s := "legs"
	for sh in SHOTS:
		if at >= float(sh[1]):
			s = sh[0]
	return s


func _update_closeup(delta: float) -> void:
	var jit := _puppet(delta if t >= DISSOLVE.y + 0.2 else 0.0)
	var shot := _shot_at(t)
	if shot != _shot:
		if _shot != "":
			_shots[_shot].visible = false
			for d in _drips[_shot]:
				d.emitting = false
		_shot = shot
		_shots[shot].visible = true
		for d in _drips[shot]:
			d.emitting = t < HEART_STOP + 0.5
	# On the beat: the picture jumps a whole pixel (never a fraction).
	var shake := Vector2.ZERO
	if _beat_t < 0.1 and t < HEART_STOP and _beats > 0:
		shake = Vector2(_rng.randi_range(-1, 1), _rng.randi_range(-1, 1))
	_root.position = shake
	_beam.visible = true
	_glow.visible = false
	match shot:
		"legs":
			_legs_shot(jit)
		"body":
			_body_shot(delta, jit)
		"face":
			_face_shot(jit)
		"badge":
			_badge_shot()
	_place_light()
	if t >= HEART_STOP + 0.3:
		for d in _drips[_shot]:
			d.emitting = false


## The torch is up out of frame in his hand; the light climbs his legs.
func _legs_shot(jit: float) -> void:
	var k := smoothstep(5.9, 9.8, t)
	var feet := _sv("legs", "feet")
	var knees := _sv("legs", "knees")
	_hit = feet.lerp(knees, k) + Vector2(sin(t * 1.3) * 22.0 * (1.0 - k) + jit * 30.0, 0.0)
	_lens = Vector2(248.0 + jit * 20.0, -150.0)
	_light_h = 170.0
	_spot.energy = 2.4
	_spot.texture_scale = 420.0 / 128.0
	_beam.energy = 0.6
	_set_frame("pool_legs", clampi(int((t - 6.0) / 0.95), 0, 3))


## All of him; his own arm holds the light. 9.8-14 it climbs to his face;
## 20-22.5 the hand opens.
func _body_shot(delta: float, jit: float) -> void:
	var sh: Dictionary = _layout.shots.body
	var face := _sv("body", "face")
	var badge := _sv("body", "badge")
	var wrist: Vector2
	var aim_target: Vector2
	if t < 20.0:
		var k := smoothstep(9.8, 14.0, t)
		aim_target = Vector2(322, 250).lerp(face + Vector2(0, 4), k) + Vector2(sin(t * 1.7) * 6.0 * (1.0 - k), 0)
		wrist = Vector2(298.0, lerpf(166.0, 158.0, k))
	else:
		var k1 := smoothstep(20.0, 20.8, t)
		aim_target = (face + Vector2(0, 4)).lerp(badge, k1)
		wrist = Vector2(297.0 + sin(t * 9.0) * (1.0 + 1.5 * k1), 166.0 + sin(t * 7.0) * 1.2)
	wrist += Vector2(_jerk * 4.0, _jerk * -3.0)
	_solve_arm(wrist, Vector2(sh.shoulder[0], sh.shoulder[1]), float(sh.upper), float(sh.fore))
	var grip := float(sh.grip)
	var lens_d := float(sh.lens)
	if not _drop.on:
		var dir := (aim_target - wrist).normalized()
		_aim = dir.angle() + jit * 0.12
		_hand.position = wrist
		_hand.rotation = _aim
		_torch.position = wrist + Vector2.from_angle(_aim) * grip
		_torch.rotation = _aim
		_lens = _torch.position + Vector2.from_angle(_aim) * lens_d
		_hit = aim_target
	else:
		_hand.position = wrist
		_hand.rotation = lerp_angle(_hand.rotation, 1.2, 1.0 - exp(-3.0 * delta))   # the empty hand sags
		_update_drop(delta, lens_d)
	_light_h = maxf(34.0, (_hit - _lens).length() * 0.55)
	_spot.energy = 2.3 if not _drop.on else (2.6 if _drop.rest else 1.5)
	_spot.texture_scale = 380.0 / 128.0
	_beam.energy = 0.6
	_glow.visible = true
	_glow.position = _lens
	_glow.scale = Vector2.ONE
	_glow.modulate.a = 0.75 + 0.15 * float(_rng.randi_range(0, 1))
	var br := _breath()
	_set_frame("body", clampi(int(round(br * 4.0)), 0, 4) if t < HEART_STOP else 0)
	_set_frame("pool_body", 0 if t < 11.9 else (1 if t < 14.0 else (2 if t < 21.2 else 3)))
	_set_frame("hand", _hand_frame())


## His head: the torch is below him, out of frame; the light shakes on it.
func _face_shot(jit: float) -> void:
	var c := _sv("face", "face")
	_hit = c + Vector2(sin(t * 2.1) * 7.0 + jit * 24.0, sin(t * 1.7) * 6.0 - 6.0)
	_lens = Vector2(250.0, 410.0)
	_light_h = 220.0
	_spot.energy = 2.5
	_spot.texture_scale = 400.0 / 128.0
	_beam.energy = 0.0
	_beam.visible = false
	_set_frame("eyes", _eye_frame())
	_set_frame("jaw", _jaw_frame())
	var mouth_on: bool = t > 14.3 and t < HEART_STOP
	for d in _drips.face:
		d.emitting = mouth_on


## The torch lies against his boot, below the frame, pointing up at it.
func _badge_shot() -> void:
	_hit = _sv("badge", "card") + Vector2(0, 6)
	_lens = Vector2(300.0, 600.0)
	_light_h = 190.0
	_spot.energy = 2.6
	_spot.texture_scale = 400.0 / 128.0
	_beam.energy = 0.5
	_set_frame("badge_cover", _badge_frame())


## The spill: the light sits at the lens (so the relief is raked from the
## torch), its texture where the beam lands. The cone: from the lens to it.
func _place_light() -> void:
	var d := maxf(1.0, (_hit - _lens).length())
	var ang := (_hit - _lens).angle()
	_spot.position = _lens
	_spot.rotation = ang
	_spot.offset = Vector2(d, 0.0)              # (Godot doesn't scale a light's offset by texture_scale)
	_spot.height = _light_h
	_beam.position = _lens
	_beam.rotation = ang
	_beam.texture_scale = d * 1.15 / 512.0
	_beam.offset = Vector2(256.0 * _beam.texture_scale, 0.0)   # the cone's tip at the lens
	_beam.height = _light_h * 0.6


func _breath() -> float:
	if t >= HEART_STOP:
		return 0.0
	if life != null and life.has_method("breath"):
		return life.breath()
	return 0.5 - 0.5 * cos(t / 3.6 * TAU)


func _set_frame(n: String, f: int) -> void:
	var s: Sprite2D = _parts[n]
	f = clampi(f, 0, s.hframes - 1)
	s.frame = f
	if not _frames_used.has(n):
		_frames_used[n] = {}
	_frames_used[n][f] = true


## Two bones, the elbow out to his side (screen left), the way a lifted arm
## hangs.
func _solve_arm(wrist: Vector2, shoulder: Vector2, upper: float, fore: float) -> void:
	var to := wrist - shoulder
	var d := clampf(to.length(), 8.0, upper + fore - 0.5)
	var c := clampf((upper * upper + d * d - fore * fore) / (2.0 * upper * d), -1.0, 1.0)
	var b := acos(c)
	var a1 := to.angle() + b
	var a2 := to.angle() - b
	var e1 := shoulder + Vector2.from_angle(a1) * upper
	var e2 := shoulder + Vector2.from_angle(a2) * upper
	var use := a1 if e1.x < e2.x else a2
	var elbow := shoulder + Vector2.from_angle(use) * upper
	_upper.position = shoulder
	_upper.rotation = use
	_fore.position = elbow
	_fore.rotation = (wrist - elbow).angle()


# ------------------------------------------------------------------ keyed frames

## Eyes (centre, at the light, looking for a way out, wide, half shut, shut):
## dazzled, a blink, wide, looking for a way, at you, at the light.
func _eye_frame() -> int:
	var keys := [[14.0, 4], [14.3, 5], [14.42, 3], [15.4, 2], [15.9, 0], [16.5, 3], [17.0, 1], [18.3, 5], [18.4, 3],
			[19.2, 0], [19.6, 3]]
	return _keyed_frame(keys)


## The jaw (shut, lips apart, open, wide): trembling, then working at the
## word, then wide when T says it for him; trembling after.
func _jaw_frame() -> int:
	var bt = Narrator._display if Narrator.get("_display") != null else null
	var w_text := ""
	var tail := ""
	if bt != null and is_instance_valid(bt) and not bt.rows.is_empty():
		w_text = String(bt.rows[0].text)
		tail = String(bt.rows[0].get("tail", ""))
	var f := 0
	if tail != "":
		if _jaw_hold < 0.0:
			_jaw_hold = t
		f = 3 if t - _jaw_hold < 1.6 else (2 if t - _jaw_hold < 2.4 else (1 if fmod(t, 0.3) < 0.15 else 0))
	elif w_text != "":
		f = [2, 1, 2, 0][int(t * 7.0) % 4]
	else:
		f = [0, 1, 0, 0, 1][int(t * 5.0) % 5]
	if f != _last_jaw and t < HEART_STOP:
		_last_jaw = f
		if f >= 2:
			AudioDirector.play_ui("wet_click", -14.0)
	return f


## The hand: shaking on the torch; at 20 s the fingers open, one by one.
func _hand_frame() -> int:
	if t < 20.0:
		return [0, 1, 0, 0, 1, 0][int(t * 11.0) % 6]
	var f := _keyed_frame([[20.0, 2], [20.3, 3], [20.55, 4], [20.8, 5]])
	if f >= 5 and not _drop.on:
		_let_go()
	return f


## The badge: you get to read it; then the flesh closes over it.
func _badge_frame() -> int:
	var at := float(SHOTS[4][1]) + BADGE_READ
	if t < at:
		return 0
	return clampi(1 + int((t - at) / 0.25), 1, 4)


func _keyed_frame(keys: Array) -> int:
	var f := int(keys[0][1])
	for k in keys:
		if t >= float(k[0]):
			f = int(k[1])
	return f


# ------------------------------------------------------------------ the drop

func _let_go() -> void:
	_drop.on = true
	_drop.pos = _torch.position
	_drop.rot = _aim
	_drop.vel = Vector2(-24, 6)
	_drop.spin = -6.5
	_drop.bounces = 0
	_drop.rest = false
	AudioDirector.play_ui("mucus_snap", -8.0)


func _update_drop(delta: float, lens_d: float) -> void:
	var floor_y := float(_layout.shots.body.floor) - 5.0
	var rest_at := Vector2(272.0, floor_y - 1.0)
	var badge := _sv("body", "badge")
	var rest_rot := (badge - rest_at).angle()
	if t >= float(SHOTS[4][1]) and not _drop.rest:
		# (a cut: by the time we're on the badge it has come to rest)
		_drop.rest = true
		_drop.bounces = maxi(_drop.bounces, 3)
		_drop.pos = rest_at
		_drop.rot = rest_rot
	if not _drop.rest:
		_drop.vel.y += GRAVITY * delta
		_drop.pos += _drop.vel * delta
		_drop.rot += _drop.spin * delta
		if _drop.pos.y >= floor_y and _drop.vel.y > 0.0:
			_drop.pos.y = floor_y
			_drop.bounces += 1
			AudioDirector.play_ui("torch_clatter", -2.0 - _drop.bounces * 5.0)
			if _drop.bounces == 1:
				AudioDirector.play_ui("splash", -6.0)
				_splash.position = _drop.pos + Vector2(0, 3)
				_splash.restart()
				_splash.emitting = true
				AudioDirector.play_ui("torch_roll", -8.0)
			_drop.vel = Vector2(_drop.vel.x * 0.5 - 20.0, -_drop.vel.y * 0.32)
			_drop.spin *= 0.6
			if _drop.bounces >= 3:
				_drop.rest = true
	else:
		# Rolled up against his boot, it comes to rest pointing up at him.
		_drop.pos = _drop.pos.lerp(rest_at, 1.0 - exp(-4.0 * delta))
		_drop.rot = lerp_angle(_drop.rot, rest_rot, 1.0 - exp(-(3.0 + _drop.bounces) * delta))
	if _drop.bounces >= 1 and not _drop.rest:
		_drop.pos.x = lerpf(_drop.pos.x, rest_at.x, 1.0 - exp(-2.0 * delta))
	_torch.position = _drop.pos
	_torch.rotation = _drop.rot
	_aim = _drop.rot
	_lens = _drop.pos + Vector2.from_angle(_drop.rot) * lens_d
	# Where it lands: spinning, wherever it points; at rest, on him (the badge).
	var reach := (badge - _lens).length() if _drop.rest else 120.0
	_hit = _lens + Vector2.from_angle(_drop.rot) * reach


# ------------------------------------------------------------------ sound

func _sound(delta: float) -> void:
	if t >= HEART_STOP:
		if not AudioDirector.is_silenced():
			# The heart stops. Nothing. Not even the hum.
			AudioDirector.silence_all(true)
		return
	_beat_t += delta
	var period := lerpf(0.86, 0.62, clampf(t / 20.0, 0.0, 1.0))
	if _beat_t >= period:
		_beat_t = 0.0
		_beats += 1
		AudioDirector.play_ui("heartbeat", 3.0)
		if player != null and is_instance_valid(player) and t < DISSOLVE.y:
			player.shake(0.5, 0.08)
	var ph := 0 if _breath() < 0.5 else 1
	if ph != _breath_phase:
		_breath_phase = ph
		AudioDirector.play_ui("breath_in" if ph == 1 else "breath_out", -1.0)
		if t > 14.0 and t < 20.0 and ph == 0:
			AudioDirector.play_ui("wheeze", -6.0)
	if t >= 14.0 and not _said:
		_said = true
		Narrator.force_say("its_warm")


# ------------------------------------------------------------------ the cut

func _cut() -> void:
	cut_done = true
	set_process(false)
	finished.emit()
	GameState.set_meta("credits_from_ending", true)
	Settings.mark_finished()           # saved now (the window title changes when the credits end)
	if player != null and is_instance_valid(player):
		player.zoom_mods.erase("snap")
	if is_inside_tree():
		get_tree().change_scene_to_file(CREDITS)


## F3: where it's up to.
func debug_line() -> String:
	var phase := "stops" if t < 0.5 else ("the arm, push in" if t < 6.0 else ("the climb" if t < 14.0 else ("the face" if t < 20.0 else ("the drop" if t < HEART_STOP else "silence"))))
	return "ENDING: %.1f s (%s)  shot %s  1x 640x360 (1 texel = 1 px)  light: 4 bands, spot %.0f px h %.0f  beam %.0f°  eyes %d jaw %d hand %d badge %d breath %d  torch %s  beats %d  frames used %d" % [
			t, phase, _shot, _spot.texture_scale * 128.0, _light_h, rad_to_deg(_aim), _parts.eyes.frame, _parts.jaw.frame,
			_parts.hand.frame, _parts.badge_cover.frame, _parts.body.frame, "dropped" if _drop.on else "held", _beats, frames_used()]


func frames_used() -> int:
	var n := 0
	for k in _frames_used:
		n += (_frames_used[k] as Dictionary).size()
	return n

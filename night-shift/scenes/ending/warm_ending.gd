class_name WarmEnding
extends Node
## The ending, "it takes the torch" (Build 0.5). About 25 s, then a hard cut
## to the credits. Started by descent.gd at the ending trigger (F3 key 7).
##
##   0      he stops. Your input does nothing. His heartbeat and his breathing,
##          loud.
##   0-6    the torch arm moves on its own, in jerks, like a puppet's; the beam
##          drags down the wall to his feet; the camera pushes in, and at 5 s
##          it dissolves into the close-up.
##   6-14   the beam climbs him. The floor's grown over his boots; he's grown
##          into the wall; his back's open and his ribs are locked into the
##          wall's; his uniform's torn; his badge is half sunk in his chest,
##          which breathes with the wall.
##   14-20  his face, alive: wet eyes moving, the jaw working. W types "its",
##          slowly, gets it wrong, puts it right; T finishes it all at once:
##          "warm down here".
##   20-24  his hand shakes, the fingers open, the torch drops, clatters and
##          rolls; the beam spins and settles on his chest, where the flesh
##          closes over the badge.
##   24     the heartbeat stops. 1 s of nothing. HARD CUT to the credits.
##
## The close-up is pixel art, the same chunky pixels as the game, just closer:
## its own low-res canvas (a SubViewport, 1 texel = 1 pixel there) shown at a
## whole-number zoom (4x, then cut to 5x on his face, then 8x on the badge;
## never in between, so no smeared pixels), on canvas layer 4 (under the film
## grain, over the world). Lit by nothing but the torch: PointLight2Ds through
## the normal and specular maps (art/ending, tools/gen_ending.py), banded and
## dithered per pixel, so it's wet where the light is and black where it isn't.

signal finished

const ART := "res://art/ending/"
const CREDITS := "res://scenes/title/credits.tscn"
const LENGTH := 25.0
const HEART_STOP := 24.0
const CUT_AT := 25.0
const DISSOLVE := Vector2(4.9, 5.9)
const SHOULDER := Vector2(232, 452)         # his right shoulder (stage px)
const UPPER_LEN := 102.0
const FORE_LEN := 100.0
const LENS_FROM_WRIST := 74.0               # wrist -> grip 20, grip -> lens 54
const FLOOR_Y := 1022.0                     # where the dropped torch lands
const BEAM_COLOR := Color(0.86, 0.93, 1.0)  # cold white (the flesh is warm)
const PX := 4                               # stage px per texel (the art is baked at this)
const ZOOM_FACE := 14.0                     # cut to 5x
const ZOOM_BADGE := 22.5                    # cut to 8x (the torch has come to rest by then)
const BADGE_AT := Vector2(352, 492)         # the badge's middle (stage px)
const AMBIENT := Color(0.11, 0.05, 0.056)   # the close-up's dark (CanvasModulate)
const POSTERIZE := """
shader_type canvas_item;
// The close-up's light, banded like pixel art: brightness in steps, dithered
// with a 4x4 ordered pattern per texel (never per screen pixel).
uniform vec2 texels = vec2(160.0, 90.0);
uniform float levels = 9.0;
const float B[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	ivec2 p = ivec2(floor(UV * texels)) % 4;
	float d = (B[p.y * 4 + p.x] + 0.5) / 16.0 - 0.5;
	float v = max(c.r, max(c.g, c.b));
	float g = sqrt(v);
	float q = clamp(floor(g * levels + 0.5 + d * 0.7) / levels, 0.0, 1.0);
	c.rgb *= v > 0.0005 ? (q * q) / v : 0.0;
	COLOR = c;
}
"""

var t := 0.0
var level
var player
var life
var cut_done := false
var _layer: CanvasLayer
var _vp: SubViewport             # the close-up's own pixel canvas
var _view: TextureRect           # ...shown at a whole-number zoom
var _zoom := 4
var _stage: Node2D
var _black: ColorRect
var _layout: Dictionary
var _parts := {}
var _skel: Skeleton2D
var _upper: Bone2D
var _fore: Bone2D
var _hand: Bone2D
var _torch: Sprite2D
var _beam: PointLight2D
var _bounce: PointLight2D
var _spot: PointLight2D          # the spill: lit from the lens, landing where it's aimed
var _hand_drips: GPUParticles2D
var _glow: Sprite2D
var _strings: Array[Line2D] = []
var _drips: Array[GPUParticles2D] = []
var _splash: GPUParticles2D
var _pools: Array[Sprite2D] = []
var _rng := RandomNumberGenerator.new()
var _world_a0 := 0.0
var _jerk := 0.0
var _jerk_v := 0.0
var _jerk_t := 0.0
var _beat_t := 0.0
var _beats := 0
var _breath_phase := -1
var _focus := Vector2(320, 985)
var _aim := 0.0                 # the beam's angle in the close-up
var _wrist := Vector2(205, 640)
var _hit := Vector2(320, 1000)
# The dropped torch (stage space): falling, bouncing, rolling, resting.
var _drop := {"on": false, "pos": Vector2.ZERO, "vel": Vector2.ZERO, "rot": 0.0, "spin": 0.0, "bounces": 0, "rest": false}
var _frames_used := {}          # part -> {frame: true} (the test counts them)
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


func _sprite(name: String, parent: Node, at := Vector2.INF) -> Sprite2D:
	var d := _part(name)
	var s := Sprite2D.new()
	s.name = name
	s.texture = load(ART + name + ".tres")
	s.centered = false
	s.hframes = int(d.get("frames", 1))
	s.scale = Vector2.ONE * PX
	if at == Vector2.INF:
		s.position = Vector2(d.pos[0], d.pos[1])
	else:
		s.position = at
	if d.has("pivot"):
		s.offset = -Vector2(d.pivot[0], d.pivot[1]) / PX
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
	_view.stretch_mode = TextureRect.STRETCH_SCALE
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_view.modulate.a = 0.0
	var sh := Shader.new()
	sh.code = POSTERIZE
	var shm := ShaderMaterial.new()
	shm.shader = sh
	_view.material = shm
	_layer.add_child(_view)
	_set_zoom(4)
	_stage = Node2D.new()
	_stage.scale = Vector2.ONE / PX
	_vp.add_child(_stage)
	# Nothing but the torch: a near-black, blood-dark ambient.
	var cm := CanvasModulate.new()
	cm.color = AMBIENT
	_vp.add_child(cm)
	_sprite("wall", _stage)
	# Old pools on the floor, the splats up the wall.
	for p in [[Vector2(320, 1034), 1.0], [Vector2(150, 1046), 0.7], [Vector2(500, 1052), 0.55]]:
		var pool := _sprite("pool", _stage, Vector2.ZERO)
		pool.centered = true
		pool.position = p[0]
		pool.scale = Vector2.ONE * float(p[1]) * PX
		_pools.append(pool)
	for sp in [["splat_0", Vector2(160, 640), 0.4], ["splat_1", Vector2(492, 700), 2.1], ["splat_2", Vector2(214, 876), 1.2], ["splat_1", Vector2(430, 930), 3.0]]:
		var s := _sprite(sp[0], _stage, Vector2.ZERO)
		s.centered = true
		s.position = sp[1]
		s.rotation = sp[2]
	_sprite("head", _stage)
	_sprite("eyes", _stage)
	_sprite("jaw", _stage)
	_sprite("torso", _stage)
	_sprite("legs", _stage)
	_sprite("badge", _stage)
	# Blood: it never stops. Drips from his opened flanks, off the rib tips,
	# from his mouth; a splash when the torch lands in it.
	_drips.append(_drip_emitter(Vector2(238, 590), Vector2(5, 110), 10))
	_drips.append(_drip_emitter(Vector2(402, 590), Vector2(5, 110), 10))
	_drips.append(_drip_emitter(Vector2(110, 610), Vector2(40, 90), 8))
	_drips.append(_drip_emitter(Vector2(532, 610), Vector2(40, 90), 8))
	var mouth := _drip_emitter(Vector2(306, 402), Vector2(3, 2), 5, 1.2)
	mouth.emitting = false
	mouth.name = "mouth_drips"
	_drips.append(mouth)
	# The torch arm: a Skeleton2D, three bones, lifted on strings.
	_skel = Skeleton2D.new()
	_stage.add_child(_skel)
	_upper = _bone("upper", _skel, SHOULDER, UPPER_LEN)
	_sprite("arm_upper", _upper, Vector2.ZERO)
	_fore = _bone("fore", _upper, Vector2(UPPER_LEN, 0), FORE_LEN)
	_sprite("arm_fore", _fore, Vector2.ZERO)
	_hand = _bone("hand", _fore, Vector2(FORE_LEN, 0), 30.0)
	_torch = _sprite("torch", _hand, Vector2(20, 0))        # under the fingers
	_sprite("hand", _hand, Vector2.ZERO)
	_hand_drips = _drip_emitter(Vector2.ZERO, Vector2(10, 3), 4, 1.4)
	_hand_drips.name = "hand_drips"
	_drips.append(_hand_drips)
	for i in 3:
		var l := Line2D.new()
		l.width = PX                                  # one texel
		l.default_color = Color(0.3, 0.07, 0.08)     # sinew, not wire
		l.joint_mode = Line2D.LINE_JOINT_ROUND
		_stage.add_child(l)
		_strings.append(l)
	# The beam, its bounce off the flesh, the glow at the lens.
	_beam = PointLight2D.new()
	_beam.texture = load(ART + "beam.png")
	_beam.texture_scale = 1.7
	_beam.offset = Vector2(256 * 1.7, 0)        # the cone's tip at the lens (offset isn't scaled)
	_beam.color = BEAM_COLOR
	_beam.energy = 1.8
	_beam.height = 46.0 / PX                     # canvas px: the stage is scaled 1/PX
	_stage.add_child(_beam)
	# The spill. His torch is a foot from what it's pointed at, so a 2D wedge
	# from the lens lights a sliver; the spill is a broad soft disc where the
	# beam lands, but the light itself sits at the lens (the offset moves the
	# texture, not the light), so the wet relief is still raked from the torch.
	_spot = PointLight2D.new()
	var sg := GradientTexture2D.new()
	sg.fill = GradientTexture2D.FILL_RADIAL
	sg.fill_from = Vector2(0.5, 0.5)
	sg.fill_to = Vector2(1.0, 0.5)
	sg.width = 256
	sg.height = 256
	var sgr := Gradient.new()
	sgr.set_color(0, Color.WHITE)
	sgr.add_point(0.45, Color(0.78, 0.78, 0.78))
	sgr.add_point(0.75, Color(0.28, 0.28, 0.28))
	sgr.set_color(sgr.get_point_count() - 1, Color(0, 0, 0))
	sg.gradient = sgr
	_spot.texture = sg
	_spot.color = BEAM_COLOR
	_spot.energy = 1.5
	_spot.height = 40.0 / PX
	_stage.add_child(_spot)
	_bounce = PointLight2D.new()
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	g.width = 128
	g.height = 128
	var gr := Gradient.new()
	gr.set_color(0, Color.WHITE)
	gr.set_color(1, Color(1, 1, 1, 0))
	g.gradient = gr
	_bounce.texture = g
	_bounce.texture_scale = 2.6
	_bounce.color = Color(1.0, 0.36, 0.32)
	_bounce.energy = 0.45
	_bounce.height = 30.0 / PX
	_stage.add_child(_bounce)
	_glow = Sprite2D.new()
	_glow.texture = load(ART + "lens_glow.png")
	var gm := CanvasItemMaterial.new()
	gm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	gm.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_glow.material = gm
	# CanvasModulate darkens even unshaded sprites: undo it, so the lens is the
	# brightest thing on screen (what you follow when it falls).
	_glow.modulate = Color(BEAM_COLOR.r / AMBIENT.r, BEAM_COLOR.g / AMBIENT.g, BEAM_COLOR.b / AMBIENT.b, 0.9)
	_stage.add_child(_glow)
	# The splash (one shot, when the torch lands).
	_splash = _drip_emitter(Vector2.ZERO, Vector2(6, 1), 26, 0.9)
	_splash.one_shot = true
	_splash.explosiveness = 1.0
	_splash.emitting = false
	var sm: ParticleProcessMaterial = _splash.process_material
	sm.direction = Vector3(0, -1, 0)
	sm.spread = 70.0
	sm.initial_velocity_min = 90.0
	sm.initial_velocity_max = 210.0
	sm.gravity = Vector3(0, 700, 0)
	_splash.name = "splash"
	_update_closeup(0.0)


## The close-up's pixel canvas: 640x360 / z texels, shown at z x.
func _set_zoom(z: int) -> void:
	_zoom = z
	_vp.size = Vector2i(640 / z, 360 / z)
	(_view.material as ShaderMaterial).set_shader_parameter("texels", Vector2(_vp.size))


func _bone(n: String, parent: Node, at: Vector2, length: float) -> Bone2D:
	var b := Bone2D.new()
	b.name = n
	b.position = at
	b.set_autocalculate_length_and_angle(false)
	b.set_length(length)
	b.set_bone_angle(0.0)
	parent.add_child(b)
	b.rest = b.transform
	return b


func _drip_emitter(pos: Vector2, extents: Vector2, amount: int, lifetime := 1.7, parent: Node = null) -> GPUParticles2D:
	var gp := GPUParticles2D.new()
	gp.position = pos
	gp.amount = amount
	gp.lifetime = lifetime
	gp.texture = load(ART + "drop.tres")
	gp.visibility_rect = Rect2(-500, -700, 1000, 1600)
	gp.local_coords = true                         # they live on the stage (it pans)
	gp.randomness = 0.6
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(extents.x, extents.y, 0)
	m.direction = Vector3(0, 1, 0)
	m.spread = 6.0
	m.gravity = Vector3(0, 340, 0)
	m.initial_velocity_min = 0.0
	m.initial_velocity_max = 18.0
	m.scale_min = 0.5 * PX                         # 1-2 texels
	m.scale_max = 1.0 * PX
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.add_point(0.8, Color(1, 1, 1, 1))
	ramp.set_color(ramp.get_point_count() - 1, Color(1, 1, 1, 0))
	var rt := GradientTexture1D.new()
	rt.gradient = ramp
	m.color_ramp = rt
	gp.process_material = m
	(parent if parent != null else _stage).add_child(gp)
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
	torch.takeover_dir = Vector2.from_angle(a + _puppet(delta))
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


## A puppet's arm: still for a moment, then yanked, overshooting, settling;
## and a tremor all the time.
func _puppet(delta: float) -> float:
	_jerk_t -= delta
	if _jerk_t <= 0.0:
		_jerk_t = _rng.randf_range(0.14, 0.5)
		_jerk_v += _rng.randf_range(-2.6, 2.6)
	_jerk_v += (-_jerk * 140.0 - _jerk_v * 9.0) * delta
	_jerk += _jerk_v * delta
	return _jerk * 0.6 + sin(t * 41.0) * 0.012 + sin(t * 23.0 + 1.0) * 0.01


# ------------------------------------------------------------------ the close-up

func _update_closeup(delta: float) -> void:
	var br := _breath()
	var jit := _puppet(0.0) if delta == 0.0 else _jerk * 0.6 + sin(t * 41.0) * 0.012
	# --- where the camera is and where the beam points
	var aim_target: Vector2
	var wrist: Vector2
	if t < 14.0:
		var k := smoothstep(6.0, 14.0, t)
		aim_target = Vector2(320.0 + sin(t * 1.3) * 26.0 * (1.0 - k), lerpf(1000.0, 332.0, k))
		wrist = Vector2(lerpf(204.0, 214.0, k), lerpf(642.0, 572.0, k))
		_focus = Vector2(320, lerpf(960.0, 345.0, smoothstep(5.6, 14.0, t)))
		_focus.y = minf(_focus.y, aim_target.y + 60.0)
	elif t < 20.0:
		# The face. The light shakes on it.
		aim_target = Vector2(320.0 + sin(t * 2.1) * 6.0, 336.0 + sin(t * 1.7) * 5.0)
		wrist = Vector2(214.0 + sin(t * 3.0) * 2.0, 572.0)
		_focus = Vector2(320, 338)
	else:
		# The hand shakes; the light slides off his face down to his chest.
		var k1 := smoothstep(20.0, 20.8, t)
		aim_target = Vector2(320, 336).lerp(Vector2(352, 494), k1)
		wrist = Vector2(214.0 + sin(t * 9.0) * (2.0 + 4.0 * k1), 572.0 + sin(t * 7.0) * 3.0)
		if t < ZOOM_BADGE:
			# Wide again (4x): his face, the hand opening; then the camera goes
			# down after the torch, a texel at a time, to the floor.
			# (Tight enough to keep it in frame at full speed: it's what you watch.)
			# Locked to the lens: the light is what you follow down.
			_focus = Vector2(320, 470)
			if _drop.on:
				_focus.y = clampf(_beam.position.y + 30.0, 470.0, 940.0)
		else:
			_focus = BADGE_AT
	wrist += Vector2(_jerk * 14.0, _jerk * -9.0)
	_wrist = wrist
	_solve_arm(wrist)
	if not _drop.on:
		# The torch is in his hand: point it.
		var dir := (aim_target - wrist).normalized()
		for i in 3:
			var lens := wrist + dir * LENS_FROM_WRIST
			dir = (aim_target - lens).normalized()
		_aim = dir.angle() + jit * 0.5
		_hand.global_rotation = _aim
		_beam.global_position = _hand.to_global(Vector2(20 + 54, 0))     # the lens
		_beam.rotation = _aim
		_hit = aim_target
	else:
		_update_drop(delta)
	_place_spot()
	_glow.global_position = _beam.global_position
	_glow.scale = Vector2.ONE * (0.8 + randf() * 0.06)
	_bounce.position = _hit                     # (stage space: the stage is scaled 1/PX)
	_hand_drips.position = _stage.to_local(_hand.to_global(Vector2(20, 12)))
	# --- the camera: whole-number zooms, hard cuts between them
	var z := 4 if t < ZOOM_FACE else (5 if t < 20.0 else (4 if t < ZOOM_BADGE else 8))
	if z != _zoom:
		_set_zoom(z)
	var half := Vector2(_vp.size) * PX * 0.5
	var fc := Vector2(clampf(_focus.x, half.x, 640.0 - half.x), clampf(_focus.y, half.y, 1120.0 - half.y))
	var shake := Vector2.ZERO
	if _beat_t < 0.1 and t < HEART_STOP and _beats > 0:
		shake = Vector2(_rng.randi_range(-1, 1), _rng.randi_range(-1, 1))     # a whole texel, on the beat
	_stage.position = (Vector2(_vp.size) * 0.5 - fc / PX).round() + shake
	# --- him: breathing with the wall, the face working, the hand
	var tf := clampi(int(round(br * 7.0)), 0, 7) if t < HEART_STOP else 0
	_set_frame("torso", tf)
	_parts.wall.scale = Vector2(1.0, 1.0 + 0.004 * br) * PX
	var bd: Dictionary = _part("badge")
	_parts.badge.position = Vector2(bd.pos[0], bd.pos[1]) + Vector2(0, -PX if br > 0.5 else 0.0)
	_set_frame("eyes", _eye_frame())
	_set_frame("jaw", _jaw_frame())
	_set_frame("hand", _hand_frame())
	_set_frame("badge", _badge_frame())
	var head_twitch := 0.0
	if t > 6.0 and t < HEART_STOP:
		# Whole texels: a tremor that catches every so often, a jerk every 2.3 s.
		head_twitch = (signf(sin(t * 17.0)) if absf(sin(t * 17.0)) > 0.93 else 0.0) + (1.0 if fmod(t, 2.3) < 0.08 else 0.0)
		head_twitch *= PX
	for n in ["head", "eyes", "jaw"]:
		var hd: Dictionary = _part(n)
		_parts[n].position = Vector2(hd.pos[0], hd.pos[1]) + Vector2(head_twitch, -PX if br > 0.5 else 0.0)
	if fmod(t, 0.7) < 0.05:                                                        # never quite still
		_parts.eyes.position += Vector2(_rng.randi_range(-1, 1), 0) * PX
	(_drips[4] as GPUParticles2D).emitting = t > 14.0 and t < HEART_STOP
	for p in _pools.size():
		_pools[p].scale = Vector2.ONE * PX * ([1.0, 0.7, 0.55][p] + clampf((t - 6.0) / 18.0, 0.0, 1.0) * [0.6, 0.3, 0.25][p])
	# --- the strings: from the dark above, to the arm, and his crown
	var su: Dictionary = _part("arm_upper")
	var sf: Dictionary = _part("arm_fore")
	var a_up := _stage.to_local(_upper.to_global(Vector2(su.string_at[0] - su.pivot[0], su.string_at[1] - su.pivot[1])))
	var a_fo := _stage.to_local(_fore.to_global(Vector2(sf.string_at[0] - sf.pivot[0], sf.string_at[1] - sf.pivot[1])))
	var sway := sin(t * 0.9) * 6.0
	_strings[0].points = PackedVector2Array([Vector2(196 + sway, -60), Vector2(a_up.x - 4, (a_up.y - 60) * 0.5), a_up])
	_strings[1].points = PackedVector2Array([Vector2(246 + sway, -60), Vector2(a_fo.x + 6, (a_fo.y - 60) * 0.55), a_fo]) if not _drop.on or t < 21.0 else PackedVector2Array([Vector2(246 + sway, -60), a_fo])
	_strings[2].points = PackedVector2Array([Vector2(330 + sway * 0.3, -60), Vector2(326 + head_twitch, 258)])


## The spill: centred on where the beam lands, wider the further it goes.
func _place_spot() -> void:
	var lens := _beam.position
	var d := maxf(1.0, (_hit - lens).length())
	var radius := 95.0 + d * 0.32 if t < 14.0 or t >= 20.0 else 88.0 + d * 0.2
	if _drop.on and _drop.rest:
		radius = 80.0                            # at rest: a tight pool on the badge
	_spot.position = lens
	_spot.rotation = (_hit - lens).angle()
	_spot.texture_scale = radius / 128.0
	_spot.offset = Vector2(d, 0.0)        # (Godot doesn't scale a light's offset by texture_scale: measured)
	_spot.energy = 1.5 if not _drop.on else (2.2 if _drop.rest else 1.2)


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


func _solve_arm(wrist: Vector2) -> void:
	var to := wrist - SHOULDER
	var d := clampf(to.length(), 20.0, UPPER_LEN + FORE_LEN - 0.5)
	var c := clampf((UPPER_LEN * UPPER_LEN + d * d - FORE_LEN * FORE_LEN) / (2.0 * UPPER_LEN * d), -1.0, 1.0)
	var b := acos(c)
	# The elbow out to his side (screen left), the way a lifted arm hangs.
	var a1 := to.angle() + b
	var e1 := SHOULDER + Vector2.from_angle(a1) * UPPER_LEN
	var a2 := to.angle() - b
	var e2 := SHOULDER + Vector2.from_angle(a2) * UPPER_LEN
	var use := a1 if e1.x < e2.x else a2
	_upper.global_rotation = use
	var elbow := SHOULDER + Vector2.from_angle(use) * UPPER_LEN
	_fore.global_rotation = (wrist - elbow).angle()


# ------------------------------------------------------------------ keyed frames

## Eyes: up at the light, a blink, terror, looking for a way, at you.
func _eye_frame() -> int:
	var keys := [[0.0, 7], [6.0, 4], [9.5, 7], [11.0, 4], [13.2, 3], [14.3, 8], [14.42, 5], [15.4, 1], [15.9, 2],
			[16.5, 5], [17.0, 6], [18.3, 8], [18.4, 6], [19.2, 0], [19.6, 6], [20.6, 3], [21.4, 4], [22.4, 9], [23.0, 6]]
	return _keyed_frame(keys)


## The jaw: shut and trembling, then working at the word, then wide when T
## says it for him; trembling after.
func _jaw_frame() -> int:
	if t < 14.0:
		return 0 if fmod(t, 0.5) < 0.38 else 1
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
		f = 4 if t - _jaw_hold < 1.6 else (3 if t - _jaw_hold < 2.4 else (1 if fmod(t, 0.3) < 0.15 else 0))
	elif w_text != "":
		f = [5, 2, 5, 3][int(t * 7.0) % 4]
	else:
		f = [0, 1, 0, 2, 1][int(t * 5.0) % 5]
	if t > 20.0:
		f = 1 if fmod(t, 0.24) < 0.12 else 0
	if f != _last_jaw and t < HEART_STOP:
		_last_jaw = f
		if f >= 3:
			AudioDirector.play_ui("wet_click", -14.0)
	return f


## The hand: shaking on the torch; at 20 s the fingers open, one by one.
func _hand_frame() -> int:
	if t < 20.0:
		return [0, 1, 0, 2][int(t * 14.0) % 4]
	var keys := [[20.0, 3], [20.3, 4], [20.55, 5], [20.8, 6], [21.05, 7]]
	var f := _keyed_frame(keys)
	if f >= 6 and not _drop.on:
		_let_go()
	return f


## The badge: half sunk; then the flesh closes over it while the light's on it.
func _badge_frame() -> int:
	if t < ZOOM_BADGE + 0.5:
		return 0                                  # you get to read it first
	return clampi(1 + int((t - ZOOM_BADGE - 0.5) / 0.2), 1, 5)


func _keyed_frame(keys: Array) -> int:
	var f := int(keys[0][1])
	for k in keys:
		if t >= float(k[0]):
			f = int(k[1])
	return f


# ------------------------------------------------------------------ the drop

func _let_go() -> void:
	_drop.on = true
	var lens := _stage.to_local(_hand.to_global(Vector2(20, 0)))      # stage space from here on
	_drop.pos = lens
	_drop.rot = _aim
	_drop.vel = Vector2(-30, 10)
	_drop.spin = -7.5
	_drop.bounces = 0
	_drop.rest = false
	# Out of the hand: the torch is in the stage now.
	_torch.reparent(_stage)
	_torch.position = lens
	_torch.rotation = _aim
	AudioDirector.play_ui("mucus_snap", -8.0)


func _update_drop(delta: float) -> void:
	var rest_at := Vector2(296, FLOOR_Y - 6.0)
	var rest_rot := (BADGE_AT - rest_at).angle()
	if t >= ZOOM_BADGE and not _drop.rest:
		# (a cut: by the time we're on the badge it has come to rest)
		_drop.rest = true
		_drop.bounces = maxi(_drop.bounces, 3)
		_drop.pos = rest_at
		_drop.rot = rest_rot
	if not _drop.rest:
		_drop.vel.y += 1500.0 * delta
		_drop.pos += _drop.vel * delta
		_drop.rot += _drop.spin * delta
		if _drop.pos.y >= FLOOR_Y and _drop.vel.y > 0.0:
			_drop.pos.y = FLOOR_Y
			_drop.bounces += 1
			AudioDirector.play_ui("torch_clatter", -2.0 - _drop.bounces * 5.0)
			if _drop.bounces == 1:
				AudioDirector.play_ui("splash", -6.0)
				_splash.position = _drop.pos
				_splash.restart()
				_splash.emitting = true
				var s := _sprite("splat_%d" % (2 - _drop.bounces % 3), _stage, Vector2.ZERO)
				s.centered = true
				s.position = _drop.pos + Vector2(0, 6)
				s.scale = Vector2(1.6, 0.7) * PX
				_stage.move_child(s, 6)
				AudioDirector.play_ui("torch_roll", -8.0)
			_drop.vel = Vector2(_drop.vel.x * 0.5 + 40.0, -_drop.vel.y * 0.32)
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
	_beam.position = _stage.to_local(_torch.to_global(Vector2(54, 0) / PX))   # the lens (sprite space is texels)
	_beam.rotation = _drop.rot
	# Where it lands: spinning, wherever it points; at rest, on him (the badge).
	var reach := (BADGE_AT - _beam.position).length() if _drop.rest else 260.0
	_hit = _beam.position + Vector2.from_angle(_drop.rot) * reach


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
	return "ENDING: %.1f s (%s)  zoom %dx  beam %.0f°  eyes %d jaw %d hand %d badge %d breath %d  torch %s  beats %d  frames used %d" % [
			t, phase, _zoom, rad_to_deg(_aim), _parts.eyes.frame, _parts.jaw.frame, _parts.hand.frame, _parts.badge.frame,
			_parts.torso.frame, "dropped" if _drop.on else "held", _beats, frames_used()]


func frames_used() -> int:
	var n := 0
	for k in _frames_used:
		n += (_frames_used[k] as Dictionary).size()
	return n

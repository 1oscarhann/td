class_name Player
extends CharacterBody2D
## The night-shift worker.
##
## A/D walk, Shift run (loud, drains stamina), Ctrl crouch (quiet, slow, fits under
## low gaps), W/S stairs, hold E to interact, mouse aims the torch, click toggles it.
## The sprite faces the direction of MOVEMENT, never the torch: walking right
## while shining left is intended and should feel exposed.
##
## Origin is at the feet (bottom centre) so floor-placed things line up easily.

@export_group("Movement")
@export var walk_speed := 55.0
@export var run_speed := 100.0
@export var crouch_speed := 26.0
@export var climb_speed := 40.0
@export var acceleration := 700.0
@export var gravity := 900.0

@export_group("Camera")
## How far (world px) the camera leans towards the mouse.
@export var camera_lead := 48.0

@export_group("Stamina")
## Seconds of running from full.
@export var stamina_max := 6.0
## Stamina regained per second while not running.
@export var stamina_regen := 0.7
## Once empty, running is locked until stamina is back above this fraction.
@export_range(0.0, 1.0) var exhausted_until := 0.5
## Out of breath and still holding Shift: a heavy jog. Slower than the Thing
## chases (75), faster than walking, so you can't outrun it forever.
@export var jog_speed := 68.0
@export var jog_noise := 150.0

@export_group("Noise radius (px)")
## How far away the Wedged Thing can hear you. Footsteps also send these as
## noise events. Crouch = 32, walk = 96, run = 220 (scary phase 2 spec).
@export var walk_noise := 96.0
@export var run_noise := 220.0
@export var crouch_noise := 32.0
@export var climb_noise := 96.0
## Standing still: you can only be heard from (almost) touching distance.
## Crouched and still in the dark you make no sound at all.
@export var still_noise := 18.0
@export var still_crouched_noise := 0.0

## Where the torch hand sits (facing right). Matches the 44 px sprite's front
## shoulder; player_visual.gd draws the arm from the shoulder to here.
const STAND_HAND := Vector2(7, -27)
const CROUCH_HAND := Vector2(10, -16)
const STAND_HEIGHT := 44.0
## Standing still underground this long -> "keep moving".
const IDLE_LINE_TIME := 15.0
## World px of floor kept visible under the feet.
const CAMERA_FLOOR_MARGIN := 18.0

var facing := 1
var crouching := false
var running := false
var climbing := false
var interacting := false
## Set by Main during death / ending sequences.
var input_locked := false
## Held by a Cable: can't walk, can still aim and toggle the torch.
var held := false
## What has you (a CableCreature), while held.
var holder = null
var _yank := 0.0                 # the struggle pose kick, 1 -> 0
var _yank_dir := 1.0             # away from what's dragging you
## Speed a Cable drags you at while held.
var pull_speed := 0.0
var stamina := 0.0
var exhausted := false
## The flooded section: how deep the water is at your feet (px) and its class
## (Flood.Depth: 0 dry, 1 ankle, 2 waist, 3 chest).
var water_depth := 0.0
var depth_class := 0
## Going through a door is free, and the rush gives you back ADRENALINE of
## your stamina (at most once every ADRENALINE_CD s).
const ADRENALINE := 0.15
const ADRENALINE_CD := 10.0
var adrenaline_cd := 0.0
var adrenaline_rushes := 0
var jogging := false
## Heavy breathing: while you're out of breath and a little after.
var _pant_left := 0.0
var _pant_t := 0.0
var _pant_in := true
var idle_time := 0.0

var _step_accum := 0.0
var _stairs: Stairs = null
var _interactable = null        # duck typed: interact_hold(), can_interact(), ...
var _active_interactable = null # the one we're currently holding E on
var _headroom := RectangleShape2D.new()
var _room_mid_y := 0.0
var _shake := 0.0
var _shake_left := 0.0

# Hiding (round 2 phase 4). See HidingSpot.
var is_hidden := false
var hiding_spot: HidingSpot = null
var holding_breath := false
var breath_held := 0.0           # seconds of held breath used up (out of BREATH_MAX); refills as you breathe
const BREATH_MAX := 4.0
var _breath_t := 0.0             # time to the next breath sound
var _breath_in := true
var _gasp_cd := 0.0

@onready var torch: Torch = $Torch
@onready var stand_shape: CollisionShape2D = $StandShape
@onready var crouch_shape: CollisionShape2D = $CrouchShape
@onready var climb_sensor: Area2D = $ClimbSensor
@onready var interact_area: Area2D = $InteractArea
@onready var prompt: InteractPrompt = $InteractPrompt
@onready var camera: Camera2D = $Camera2D
@onready var glow: PointLight2D = $Glow


func _ready() -> void:
	add_to_group("player")
	GameState.player = self
	stamina = stamina_max
	# Space between the crouched head and the standing head. Must be clear to stand up.
	_headroom.size = Vector2(8, 16)
	# Dim glow so the player never fully vanishes. Its cull mask excludes the
	# creature bit, so it can never reveal a creature: only the torch does that.
	glow.texture = LightTextures.radial(96)
	glow.range_item_cull_mask = GameState.LIGHT_ENV
	collision_layer = GameState.LAYER_PLAYER
	collision_mask = GameState.LAYER_WORLD | GameState.LAYER_STAIR_PLATFORM | GameState.LAYER_FLESH
	climb_sensor.collision_mask = GameState.LAYER_CLIMB
	interact_area.collision_mask = GameState.LAYER_INTERACT


func _physics_process(delta: float) -> void:
	_measure_room()
	_update_water()
	adrenaline_cd = maxf(0.0, adrenaline_cd - delta)
	if input_locked:
		_locked_move(delta)
		return
	if is_hidden:
		_hidden_move(delta)
		return
	if Input.is_action_just_pressed("torch_toggle") and not interacting:
		torch.toggle()
	if held:
		_held_move(delta)
		return
	if _update_interact(delta):
		return
	_update_crouch()
	_update_climb_state()
	if climbing:
		_climb_move(delta)
	else:
		_ground_move(delta)
	_update_hand()
	_update_idle(delta)


func _process(delta: float) -> void:
	_update_camera(delta)


## Camera framing (zoom 1 at 640x360). Framed on the ROOM, not just the player: it aims at the middle between the
## floor and ceiling you're standing in, clamped so your feet and head always
## stay on screen. Rooms fill the view instead of leaving big rock bands.
## It also leans a little towards the mouse so aiming into the dark shows you
## more of that side.
func _update_camera(delta: float) -> void:
	var vp := get_viewport()
	var view := vp.get_visible_rect().size / camera.zoom
	var m := vp.get_mouse_position() / vp.get_visible_rect().size - Vector2(0.5, 0.5)
	var feet := global_position.y
	var target_y := clampf(_room_mid_y,
			feet + CAMERA_FLOOR_MARGIN - view.y * 0.5,   # floor stays in view
			feet - STAND_HEIGHT - 10.0 + view.y * 0.5)   # head stays in view
	var target := Vector2(m.x * camera_lead, target_y - feet)
	var zoom := 1.0
	if is_hidden and hiding_spot != null:
		if hiding_spot.kind in ["shelf", "pallet"]:
			target = Vector2(0, -16)        # floor level: its legs go past at eye level
			zoom = 1.3
		else:
			target = Vector2(0, -30)
			zoom = 1.15
	for k in zoom_mods:
		zoom *= float(zoom_mods[k])
	if zoom_mods.has("snap"):
		# A whole-number zoom, cut not slid, and nothing else multiplied in
		# (the ending: pixel art never at an in-between zoom).
		var z := float(zoom_mods.snap)
		camera.zoom = Vector2(z, z)
	else:
		camera.zoom = camera.zoom.lerp(Vector2(zoom, zoom), clampf(delta * 3.0, 0.0, 1.0))
	camera.position = camera.position.lerp(target, clampf(delta * 4.0, 0.0, 1.0))
	if _shake_left > 0.0:
		_shake_left -= delta
		var k := clampf(_shake_left / 0.3, 0.0, 1.0)
		camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)).round() * _shake * k
	else:
		_shake = 0.0
		camera.offset = Vector2.ZERO


# ------------------------------------------------------------------------ hiding

func hide_in(spot: HidingSpot) -> void:
	if is_hidden:
		return
	interacting = false
	_active_interactable = null
	prompt.set_state(false, 0.0)
	velocity = Vector2.ZERO
	if crouching:
		_set_crouch(false)
	global_position = spot.hide_point()
	spot.set_occupied(true, false)
	# The Thing decides whether it saw you go in (it marks the spot), while
	# you're still in view.
	GameState.player_hiding.emit(spot)
	is_hidden = true
	hiding_spot = spot
	holding_breath = false
	breath_held = 0.0
	_gasp_cd = 0.0
	_breath_t = 1.0
	torch.release_aim()
	torch.set_on(false)                 # off, and it stays off in here
	var vis: Node2D = $Visual
	vis.visible = not spot.is_enclosed()
	if spot.kind in ["shelf", "pallet"]:
		vis.rotation = -PI * 0.5 * float(facing)    # lying flat
		vis.position = Vector2(-float(facing) * 14.0, -2.0)
	AudioDirector.play_at("scrape", global_position, -20.0, 0.1, 300.0, 1.6)
	_set_hide_view(spot.kind)


func leave_hiding(silent := false) -> void:
	if not is_hidden:
		return
	is_hidden = false
	holding_breath = false
	var vis: Node2D = $Visual
	vis.visible = true
	vis.rotation = 0.0
	vis.position = Vector2.ZERO
	if hiding_spot != null:
		hiding_spot.set_occupied(false)
		global_position = hiding_spot.hide_point()
	hiding_spot = null
	if not silent:
		AudioDirector.play_at("scrape", global_position, -20.0, 0.1, 300.0, 1.4)
	_set_hide_view("")


func _set_hide_view(kind: String) -> void:
	var scene := get_tree().current_scene
	if scene != null and scene.has_node("UI") and scene.get_node("UI").has_method("set_hide_view"):
		scene.get_node("UI").set_hide_view(kind)


## Inside a hiding spot: still, dark, breathing. E gets you out; hold Shift to
## hold your breath (max 4 s, then a gasp it can hear).
func _hidden_move(delta: float) -> void:
	velocity = Vector2.ZERO
	idle_time = 0.0
	if Input.is_action_just_pressed("interact"):
		leave_hiding()
		return
	# The 4 s is a budget, not a per-press timer: letting go and pressing again
	# doesn't reset it. It refills at the rate you breathe, and after you let go
	# you need at least a second of breathing (_gasp_cd) before you can hold again.
	_gasp_cd = maxf(0.0, _gasp_cd - delta)
	var want_hold := Input.is_action_pressed("run") and _gasp_cd <= 0.0
	if want_hold and not holding_breath:
		holding_breath = true
	if holding_breath:
		breath_held += delta
		if breath_held >= BREATH_MAX:
			# Can't any more: a loud, ragged gasp.
			holding_breath = false
			breath_held = 0.0
			_gasp_cd = 2.0
			_breath_t = 0.5
			AudioDirector.play_at("gasp", global_position, -2.0, 0.05, 700.0)
			GameState.make_noise(global_position, 170.0, "gasp")
		elif not want_hold:
			holding_breath = false
			_gasp_cd = 1.0
			_breath_t = 0.4
			AudioDirector.play_at("exhale", global_position, -20.0, 0.08, 300.0)
		return
	breath_held = maxf(0.0, breath_held - delta)
	# Breathing: slow and quiet, faster and louder as the tension rises.
	_breath_t -= delta
	if _breath_t <= 0.0:
		var tn: float = GameState.tension
		_breath_t = lerpf(1.5, 0.6, tn) if _breath_in else lerpf(1.8, 0.7, tn)
		AudioDirector.play_at("breath_in" if _breath_in else "breath_out", global_position,
				lerpf(-30.0, -14.0, tn), 0.08, 320.0)
		_breath_in = not _breath_in


## Middle of the open space at the player's x (floor-to-ceiling raycasts).
func _measure_room() -> void:
	var space := get_world_2d().direct_space_state
	var from := global_position + Vector2(0, -8)
	var down := space.intersect_ray(PhysicsRayQueryParameters2D.create(
			from, from + Vector2(0, 64), GameState.LAYER_WORLD))
	# (360: zone 4's tallest rooms are 256 px; a shorter ray missed their
	# ceiling and framed them off-centre.)
	var up := space.intersect_ray(PhysicsRayQueryParameters2D.create(
			from, from + Vector2(0, -360), GameState.LAYER_WORLD))
	var floor_y := global_position.y
	var ceil_y := global_position.y - 120.0
	if not down.is_empty():
		var dp: Vector2 = down.position
		floor_y = dp.y
	if not up.is_empty():
		var upos: Vector2 = up.position
		ceil_y = upos.y
	_room_mid_y = (floor_y + ceil_y) * 0.5


## Teleport to a checkpoint and reset transient state.
func respawn(pos: Vector2) -> void:
	if is_hidden:
		leave_hiding(true)
	global_position = pos
	velocity = Vector2.ZERO
	_set_climbing(false, null)
	if crouching:
		_set_crouch(false)
	interacting = false
	release_hold()
	_active_interactable = null
	torch.release_aim()
	torch.set_on(true, false)
	stamina = stamina_max
	exhausted = false
	jogging = false
	_pant_left = 0.0
	idle_time = 0.0
	snap_camera()


## Let go of any stairs (used before teleports).
func stop_climbing() -> void:
	_set_climbing(false, null)


## How far away something can hear you right now: depends only on how you're
## moving. Standing still in the dark, crouched, you're nearly silent.
func hearing_radius() -> float:
	if is_hidden:
		# Your breathing: barely anything calm, more when you're scared. Held: nothing.
		return 0.0 if holding_breath else lerpf(8.0, 36.0, GameState.tension)
	if climbing:
		return climb_noise
	if absf(velocity.x) < 4.0:
		var still := still_crouched_noise if crouching else still_noise
		return maxf(still, 36.0) if _pant_left > 0.0 else still    # panting gives you away
	if crouching:
		return crouch_noise
	if running:
		return run_noise
	if jogging:
		return jog_noise
	return walk_noise


## Small screen shake (world px) for `time` seconds.
func shake(strength: float, time: float) -> void:
	if not Settings.screen_shake:
		return                              # (settings: screen shake off)
	_shake = maxf(_shake, strength)
	_shake_left = maxf(_shake_left, time)


## Jump the camera straight to its framed position (no smoothing).
func snap_camera() -> void:
	_measure_room()
	var view := get_viewport().get_visible_rect().size / camera.zoom
	var feet := global_position.y
	var y := clampf(_room_mid_y, feet + CAMERA_FLOOR_MARGIN - view.y * 0.5,
			feet - STAND_HEIGHT - 10.0 + view.y * 0.5)
	camera.position = Vector2(0, y - feet)
	camera.reset_smoothing()


# ---------------------------------------------------------------------- movement

func _ground_move(delta: float) -> void:
	var dir := Input.get_axis("move_left", "move_right")
	var wants_run := Input.is_action_pressed("run") and absf(dir) > 0.1 and not crouching and depth_class < 2
	running = wants_run and not exhausted
	jogging = wants_run and exhausted
	_update_stamina(delta)
	_update_panting(delta)

	var speed := walk_speed
	if crouching:
		speed = crouch_speed
	elif running:
		speed = run_speed
	elif jogging:
		speed = jog_speed
	if GameState.changed:
		speed *= 0.72   # near the end: slower, stiffer. Never explained.
	if depth_class >= 2:
		speed *= [1.0, 1.0, 0.75, 0.7][depth_class]  # wading: waist 75%, chest 70% (never under 70%)
	speed *= grip                                   # zone 4: the floor grips your feet
	velocity.x = move_toward(velocity.x, dir * speed, acceleration * delta)
	velocity.y += gravity * delta
	if absf(dir) > 0.1:
		facing = 1 if dir > 0.0 else -1
	_step_up(dir, delta)
	# A push from the world (zone 4's peristalsis): it carries you along, it
	# never replaces your own walking.
	velocity.x += ext_push
	move_and_slide()
	velocity.x -= ext_push
	ext_push = move_toward(ext_push, 0.0, 60.0 * delta)

	if is_on_floor() and absf(velocity.x) > 4.0:
		_step_accum += absf(velocity.x) * delta
		var stride := 10.0 if crouching else (20.0 if running else 14.0)
		if _step_accum >= stride:
			_step_accum -= stride
			_footstep()


## Steps (round 2): walk up a ledge of up to one tile without jumping. Only if
## there's room above it (a real wall stops you as before).
const STEP_HEIGHT := 17.0
func _step_up(dir: float, delta: float) -> void:
	if not is_on_floor() or absf(dir) < 0.1:
		return
	var motion := Vector2(signf(dir) * maxf(absf(velocity.x) * delta, 1.0) + signf(dir), 0.0)
	if not test_move(global_transform, motion):
		return
	var up := Vector2(0, -STEP_HEIGHT)
	if test_move(global_transform, up) or test_move(global_transform.translated(up), motion):
		return
	global_position.y -= STEP_HEIGHT
	camera.position.y += STEP_HEIGHT   # the view doesn't jump with you


func _held_move(delta: float) -> void:
	velocity.x = pull_speed
	velocity.y += gravity * delta
	move_and_slide()
	_update_hand()
	# The struggle: every E yanks your leg against the pull.
	if absf(pull_speed) > 0.1:
		_yank_dir = -signf(pull_speed)
	facing = int(_yank_dir) if _yank_dir != 0.0 else facing
	if Input.is_action_just_pressed("interact"):
		_yank = 1.0
		shake(1.2, 0.1)
		if holder != null and is_instance_valid(holder) and holder.has_method("struggle"):
			holder.struggle()
	_yank = move_toward(_yank, 0.0, delta * 6.0)
	# Leaning away from the pull, the leg dragged out behind; each yank throws
	# you further away (and the more the coils give, the further you get).
	var give: float = holder.escape if holder != null and is_instance_valid(holder) and "escape" in holder else 0.0
	var vis: Node2D = $Visual
	vis.rotation = _yank_dir * (0.10 + 0.22 * _yank + 0.08 * give)
	vis.position = Vector2(_yank_dir * (2.0 * _yank + 3.0 * give), -1.0 * _yank)


## A Cable just got your ankle: you stumble towards it, the torch jerks.
func on_grabbed(towards: float) -> void:
	velocity.x = 0.0
	_yank_dir = -towards if towards != 0.0 else -float(facing)
	_yank = 0.0
	var vis: Node2D = $Visual
	vis.rotation = towards * 0.35                # the stumble
	vis.position = Vector2(towards * 3.0, 0)
	shake(2.5, 0.35)
	torch.global_rotation += randf_range(0.5, 0.9) * (1.0 if randf() < 0.5 else -1.0)
	torch.flicker(0.2)


## Let go (escaped, respawned): stand up straight again.
func release_hold() -> void:
	held = false
	holder = null
	pull_speed = 0.0
	_yank = 0.0
	if not is_hidden:
		var vis: Node2D = $Visual
		vis.rotation = 0.0
		vis.position = Vector2.ZERO


func _locked_move(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, acceleration * delta)
	if climbing:
		velocity.y = 0.0
	else:
		velocity.y += gravity * delta
	move_and_slide()


const WATER_SPLASH_NOISE := 260.0

## The flooded section: how deep you're standing (Flood).
func _update_water() -> void:
	var fl = GameState.flood
	if fl == null:
		water_depth = 0.0
		depth_class = 0
	else:
		water_depth = fl.depth_at(global_position)
		depth_class = fl.depth_class(global_position)
	if torch != null:
		torch.hold_high = depth_class >= 3     # chest deep: held up out of the water


## Through a door (TestLevel.use_door, after the fade): +15% stamina, once per 10 s.
func door_adrenaline() -> bool:
	if adrenaline_cd > 0.0:
		return false
	adrenaline_cd = ADRENALINE_CD
	adrenaline_rushes += 1
	stamina = minf(stamina + stamina_max * ADRENALINE, stamina_max)
	if exhausted and stamina >= stamina_max * exhausted_until:
		exhausted = false
	return true


func _update_stamina(delta: float) -> void:
	if depth_class >= 2:
		return              # waist or chest deep: it neither drains nor comes back
	if running:
		stamina = maxf(stamina - delta, 0.0)
		if stamina <= 0.0:
			exhausted = true
	else:
		# Jogging still recovers, but half as fast as walking or standing.
		stamina = minf(stamina + stamina_regen * (0.5 if jogging else 1.0) * delta, stamina_max)
		if exhausted and stamina >= stamina_max * exhausted_until:
			exhausted = false


## Out of breath: heavy, ragged breathing, loud enough for it to hear you if
## you stand still close by. It carries on a couple of seconds after.
func _update_panting(delta: float) -> void:
	if exhausted:
		_pant_left = 2.5
	_pant_left = maxf(0.0, _pant_left - delta)
	if _pant_left <= 0.0:
		return
	_pant_t -= delta
	if _pant_t <= 0.0:
		_pant_t = randf_range(0.3, 0.42) if exhausted else randf_range(0.5, 0.7)
		AudioDirector.play_at("breath_in" if _pant_in else "breath_out", global_position + Vector2(0, -36),
				-6.0 if exhausted else -12.0, 0.1, 360.0, 1.15)
		_pant_in = not _pant_in


func is_panting() -> bool:
	return _pant_left > 0.0


## Zone 4: extra camera zoom factors by name (breathing, the ending...); the
## camera multiplies them all.
var zoom_mods := {}
## Zone 4: a sideways push (px/s) from the world, decaying; and the floor's grip
## on your feet (1 = none).
var ext_push := 0.0
var grip := 1.0

signal stepped(pos: Vector2)


## Every footstep is both a sound and a noise event creatures can hear.
func _footstep() -> void:
	stepped.emit(global_position)
	var noise := walk_noise
	# Quiet in the mix (creatures should be what you hear), but running is
	# clearly louder than walking.
	var vol := -21.0
	if crouching:
		noise = crouch_noise
		vol = -31.0
	elif running:
		noise = run_noise
		vol = -11.0
	elif jogging:
		noise = jog_noise
		vol = -14.0
	if depth_class >= 1:
		# In the water: walking is a quiet slosh, anything faster a loud splash
		# (and loud means heard). Standing still is silent.
		var fast := running or jogging
		var radius: float = [0.0, 90.0, 70.0, 55.0][depth_class]
		if fast:
			radius = WATER_SPLASH_NOISE
		AudioDirector.play_at("splash" if fast else "slosh", global_position, -8.0 if fast else -19.0, 0.15)
		GameState.make_noise(global_position, radius, "running" if fast else "footsteps")
		return
	# Inside it, every step is wet.
	AudioDirector.play_at("wet_step" if GameState.zone == 4 else "step", global_position, vol + (3.0 if GameState.zone == 4 else 0.0), 0.12)
	GameState.make_noise(global_position, noise, "running" if (running or jogging) and not crouching else "footsteps")


func _update_hand() -> void:
	var hand := CROUCH_HAND if crouching else STAND_HAND
	torch.position = Vector2(hand.x * facing, hand.y)


func _update_idle(delta: float) -> void:
	if velocity.length() < 2.0:
		idle_time += delta
	else:
		idle_time = 0.0


# ------------------------------------------------------------------------ crouch

func _update_crouch() -> void:
	var wants := Input.is_action_pressed("crouch") and not climbing and depth_class < 2
	if wants and not crouching:
		_set_crouch(true)
	elif not wants and crouching and _has_headroom():
		_set_crouch(false)


func _set_crouch(on: bool) -> void:
	crouching = on
	stand_shape.disabled = on
	crouch_shape.disabled = not on


## Can't stand up under a low ceiling: you stay crouched until there's room.
func _has_headroom() -> bool:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _headroom
	query.transform = Transform2D(0.0, global_position + Vector2(0, -33))
	query.collision_mask = GameState.LAYER_WORLD | GameState.LAYER_FLESH
	return get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


# ------------------------------------------------------------------------ stairs
# Stairwells are latched with W/S. While latched there's no gravity and the
# one-way platform at the top is ignored, so you can climb down through it.

func _find_stairs() -> Stairs:
	for area in climb_sensor.get_overlapping_areas():
		var s := area.get_parent() as Stairs
		if s != null:
			return s
	return null


func _update_climb_state() -> void:
	var stairs := _find_stairs()
	if stairs == null:
		if climbing:
			_set_climbing(false, null)
		return
	var v := Input.get_axis("move_up", "move_down")
	var feet := global_position.y
	if climbing and stairs != _stairs:
		_stairs = stairs   # teleported between stairwells: hold on to the one you're in
	if not climbing:
		if v < -0.1 and feet > stairs.top_y + 2.0:
			_set_climbing(true, stairs)
		elif v > 0.1 and feet < stairs.bottom_y - 2.0:
			_set_climbing(true, stairs)
		return
	# Up-stairs deeper down end in a hatch: reaching the top takes you up.
	if stairs.exit_up and feet < stairs.top_y + STAND_HEIGHT + 4.0:
		_set_climbing(false, null)
		stairs.exited_up.emit(stairs)
		return
	# Off the top: feet just above the landing, gravity drops us onto the platform.
	if feet < stairs.top_y - 3.0:
		_set_climbing(false, null)
		return
	# Walk off at the bottom. (Near the bottom counts too: let go of S a few px
	# early and you'd otherwise hover there, since there's no gravity on stairs.)
	if (is_on_floor() or feet >= stairs.bottom_y - 6.0) and v >= 0.0 \
			and absf(Input.get_axis("move_left", "move_right")) > 0.1:
		_set_climbing(false, null)


func _set_climbing(on: bool, stairs: Stairs) -> void:
	climbing = on
	_stairs = stairs
	velocity = Vector2.ZERO
	if on:
		collision_mask = GameState.LAYER_WORLD | GameState.LAYER_FLESH
		if crouching:
			_set_crouch(false)
	else:
		collision_mask = GameState.LAYER_WORLD | GameState.LAYER_STAIR_PLATFORM | GameState.LAYER_FLESH


func _climb_move(delta: float) -> void:
	var v := Input.get_axis("move_up", "move_down")
	# The basement door's locked at the top: the handle won't turn.
	if v < -0.1 and _stairs.top_blocked and global_position.y <= _stairs.top_y + 40.0:
		v = 0.0
		_stairs.top_tried.emit(_stairs)
	# The stairs that get longer: past the middle, quietly back up a flight.
	if v > 0.1 and _stairs.extra_loops > 0 and global_position.y > _stairs.top_y + _stairs.height * 0.55:
		_stairs.extra_loops -= 1
		global_position.y -= 48.0
		camera.reset_smoothing()
	if v > 0.1 and global_position.y >= _stairs.bottom_y - 1.0:
		_stairs.reached_bottom.emit(_stairs)
	velocity.y = v * climb_speed
	# Centre on the stairs, but never yank sideways faster than walking.
	velocity.x = clampf((_stairs.center_x - global_position.x) * 10.0, -walk_speed, walk_speed)
	move_and_slide()
	if absf(v) > 0.1 and not is_on_floor():
		_step_accum += climb_speed * delta
		if _step_accum >= 9.0:
			_step_accum -= 9.0
			AudioDirector.play_at("step", global_position, -13.0, 0.1, 600.0, 1.3)
			GameState.make_noise(global_position, climb_noise, "climbing")


# ---------------------------------------------------------------------- interact

## Returns true while an interaction is consuming this frame's movement.
func _update_interact(delta: float) -> bool:
	_interactable = _find_interactable()
	var holding := Input.is_action_pressed("interact")
	if _interactable != null and holding and is_on_floor() and not climbing:
		if not interacting or _active_interactable != _interactable:
			interacting = true
			_active_interactable = _interactable
			if _interactable.requires_two_hands:
				# Two hands on the board: the torch ends up pointing at the floor.
				var p: Vector2 = _interactable.get_interact_point()
				torch.force_aim(Vector2(signf(p.x - global_position.x) * 0.35, 1.0))
		var point: Vector2 = _interactable.get_interact_point()
		facing = 1 if point.x >= global_position.x else -1
		_interactable.interact_hold(self, delta)
		velocity.x = move_toward(velocity.x, 0.0, acceleration * delta)
		velocity.y += gravity * delta
		move_and_slide()
		_update_hand()
		_update_prompt()
		idle_time = 0.0
		return true

	if interacting:
		interacting = false
		torch.release_aim()
		if _active_interactable != null and is_instance_valid(_active_interactable):
			_active_interactable.interact_release()
		_active_interactable = null
	_update_prompt()
	return false


## The nearest thing in reach that can be used right now (several can overlap,
## e.g. the CCTV monitor and the torch under the same counter).
func _find_interactable():
	var best = null
	var best_d := INF
	for area in interact_area.get_overlapping_areas():
		var target = area.get_parent()
		if target.has_method("interact_hold") and target.can_interact():
			var p: Vector2 = target.get_interact_point()
			var d := absf(p.x - global_position.x)
			if d < best_d:
				best_d = d
				best = target
	return best


func _update_prompt() -> void:
	if _interactable == null:
		prompt.set_state(false, 0.0)
		return
	prompt.global_position = _interactable.get_prompt_point()
	prompt.set_state(true, _interactable.get_progress())

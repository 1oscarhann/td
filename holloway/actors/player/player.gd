class_name Player
extends CharacterBody2D
## The player: 8-direction movement, walk/sneak/sprint, melee, health,
## interaction and footstep "noise" that zombies can hear.
## Visuals live in PlayerVisual so placeholder art can be swapped freely.

signal health_changed(current: int, maximum: int)
signal died
signal move_mode_changed(mode: int)
## Every footstep/attack noise, for the HUD noise meter.
signal noise_made(radius: float)
## A cutscene-driven walk_path() reached its end.
signal path_finished

enum MoveMode { WALK, SNEAK, SPRINT }

## Physics layer 3 ("zombies") as a bit mask, for the melee hit query.
const ZOMBIE_MASK := 1 << 2

@export_group("Movement")
@export var walk_speed := 72.0
@export var sneak_speed := 36.0
@export var sprint_speed := 120.0
@export var acceleration := 900.0
@export var friction := 1200.0

@export_group("Noise")
## How far (px) footsteps carry in each mode. Zombies halve it through walls.
@export var walk_noise := 90.0
@export var sneak_noise := 20.0
@export var sprint_noise := 200.0
@export var attack_noise := 110.0
@export var step_interval := 0.32
## Sneaking also shrinks how far away zombies can SEE you (multiplier).
@export_range(0.1, 1.0) var sneak_visibility := 0.6

@export_group("Combat")
@export var max_health := 100
@export var attack_damage := 1
## Distance from the body to the centre of the hit circle.
@export var attack_reach := 14.0
@export var attack_radius := 11.0
@export var attack_windup := 0.08
@export var attack_cooldown := 0.45
@export var attack_knockback := 140.0
@export var hurt_invulnerability := 0.6

var health := 100
var facing := Vector2.DOWN
var move_mode: MoveMode = MoveMode.WALK
var is_dead := false

var _step_timer := 0.0
var _cooldown_timer := 0.0
var _windup_timer := -1.0  # >= 0 while an attack is winding up
var _invuln_timer := 0.0
var _script_path: ScriptedPath  # set while a cutscene walks us somewhere

@onready var visual: PlayerVisual = $Visual
@onready var interact_area: Area2D = $InteractArea
@onready var camera: CameraRig = $Camera


func _ready() -> void:
	add_to_group("player")
	health = max_health


func _physics_process(delta: float) -> void:
	_tick_timers(delta)
	var input_dir := Vector2.ZERO
	var speed := _speed_for(move_mode)
	if _script_path:
		# A cutscene is walking us: same movement code, scripted direction.
		input_dir = _follow_script_path(delta)
		speed = _script_path.speed if _script_path else 0.0
	elif can_act():
		input_dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		_update_move_mode()
		speed = _speed_for(move_mode)
		if Input.is_action_just_pressed("attack"):
			_start_attack()
		if Input.is_action_just_pressed("interact"):
			_try_interact()
	elif move_mode != MoveMode.WALK:
		_set_move_mode(MoveMode.WALK)
	if input_dir != Vector2.ZERO:
		# Snap facing to 8 directions (handy for 8-way sprites later).
		facing = Vector2.RIGHT.rotated(snappedf(input_dir.angle(), PI / 4.0))
	_move(input_dir, speed, delta)
	_footsteps(delta)
	visual.update_visual(facing, velocity, move_mode == MoveMode.SNEAK)


func can_act() -> bool:
	return not is_dead and not Game.is_input_locked()


# --- Movement ---------------------------------------------------------------

func _move(input_dir: Vector2, speed: float, delta: float) -> void:
	if _windup_timer >= 0.0:
		speed *= 0.4  # commit to the swing a little
	var rate := acceleration if input_dir != Vector2.ZERO else friction
	velocity = velocity.move_toward(input_dir * speed, rate * delta)
	move_and_slide()


# --- Cutscene control ---------------------------------------------------------
# Cutscenes puppet the player through these (see Cutscene.move_actor & co).

func walk_path(points: PackedVector2Array, speed: float) -> void:
	_script_path = ScriptedPath.new(points, speed, global_position)


func is_walking() -> bool:
	return _script_path != null


func stop_walking() -> void:
	_script_path = null


func face_direction(dir: Vector2) -> void:
	if dir != Vector2.ZERO:
		facing = Vector2.RIGHT.rotated(snappedf(dir.angle(), PI / 4.0))


## The swing animation + sound, without hitting anything (scripted kills).
func play_attack_animation() -> void:
	visual.play_attack(facing)
	Audio.play("swing", -6.0)


func _follow_script_path(delta: float) -> Vector2:
	var dir := _script_path.step(global_position, delta)
	if _script_path.timed_out():
		global_position = _script_path.final_point()
		dir = Vector2.ZERO
	if dir == Vector2.ZERO:
		_script_path = null
		path_finished.emit()
	return dir


func _update_move_mode() -> void:
	var mode := MoveMode.WALK
	if Input.is_action_pressed("sneak"):
		mode = MoveMode.SNEAK
	elif Input.is_action_pressed("sprint"):
		mode = MoveMode.SPRINT
	_set_move_mode(mode)


func _set_move_mode(mode: MoveMode) -> void:
	if mode != move_mode:
		move_mode = mode
		move_mode_changed.emit(mode)


func _speed_for(mode: MoveMode) -> float:
	match mode:
		MoveMode.SNEAK:
			return sneak_speed
		MoveMode.SPRINT:
			return sprint_speed
	return walk_speed


# --- Noise ------------------------------------------------------------------

func _footsteps(delta: float) -> void:
	if velocity.length() < 12.0:
		_step_timer = 0.0  # first step after stopping is immediate
		return
	_step_timer -= delta
	if _step_timer <= 0.0:
		_step_timer = step_interval * (0.75 if move_mode == MoveMode.SPRINT else 1.0)
		make_noise(_noise_for(move_mode))


func _noise_for(mode: MoveMode) -> float:
	match mode:
		MoveMode.SNEAK:
			return sneak_noise
		MoveMode.SPRINT:
			return sprint_noise
	return walk_noise


func make_noise(radius: float) -> void:
	NoiseBus.emit(get_tree(), global_position, radius, self)
	noise_made.emit(radius)


## Multiplier on how far zombies can see the player. Hook for light levels later.
func get_visibility() -> float:
	return sneak_visibility if move_mode == MoveMode.SNEAK else 1.0


# --- Combat -----------------------------------------------------------------

func _start_attack() -> void:
	if _cooldown_timer > 0.0 or _windup_timer >= 0.0:
		return
	_cooldown_timer = attack_cooldown
	_windup_timer = attack_windup
	visual.play_attack(facing)
	Audio.play("swing", -8.0, &"SFX", randf_range(0.9, 1.1))
	make_noise(attack_noise)


func _tick_timers(delta: float) -> void:
	_cooldown_timer = maxf(_cooldown_timer - delta, 0.0)
	_invuln_timer = maxf(_invuln_timer - delta, 0.0)
	if _windup_timer >= 0.0:
		_windup_timer -= delta
		if _windup_timer < 0.0 and not is_dead:
			_apply_attack_hits()


func _apply_attack_hits() -> void:
	var shape := CircleShape2D.new()
	shape.radius = attack_radius
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	# -6: aim at body height rather than at the feet.
	query.transform = Transform2D(0.0, global_position + Vector2(0, -6) + facing * attack_reach)
	query.collision_mask = ZOMBIE_MASK
	var hits := get_world_2d().direct_space_state.intersect_shape(query, 8)
	for hit in hits:
		var body: Object = hit["collider"]
		if body and body.has_method("take_hit"):
			body.take_hit(attack_damage, global_position, attack_knockback)
			camera.add_trauma(0.15)


func take_damage(amount: int, from_position: Vector2) -> void:
	if is_dead or _invuln_timer > 0.0:
		return
	health = maxi(health - amount, 0)
	_invuln_timer = hurt_invulnerability
	velocity += (global_position - from_position).normalized() * 160.0
	camera.add_trauma(0.5)
	visual.flash_hurt()
	Audio.play("hit", -2.0, &"SFX", 0.8)
	health_changed.emit(health, max_health)
	if health == 0:
		_die()


func heal(amount: int) -> void:
	health = mini(health + amount, max_health)
	health_changed.emit(health, max_health)


func _die() -> void:
	is_dead = true
	velocity = Vector2.ZERO
	visual.play_death()
	died.emit()
	Game.player_died()


# --- Interaction ------------------------------------------------------------

## Nearest enabled Interactable in reach, or null. The HUD uses this for prompts.
func get_interaction_target() -> Interactable:
	var best: Interactable = null
	var best_dist := INF
	for area in interact_area.get_overlapping_areas():
		var candidate := area as Interactable
		if candidate == null or not candidate.enabled:
			continue
		var dist := global_position.distance_squared_to(candidate.global_position)
		if dist < best_dist:
			best = candidate
			best_dist = dist
	return best


func _try_interact() -> void:
	var target := get_interaction_target()
	if target:
		target.interact(self)


# --- Save / load ------------------------------------------------------------

func get_save_data() -> Dictionary:
	return {
		"position": JsonUtil.vec2_to_array(global_position),
		"facing": JsonUtil.vec2_to_array(facing),
		"health": health,
	}


func load_save_data(data: Dictionary) -> void:
	if data.is_empty():
		return
	global_position = JsonUtil.array_to_vec2(data.get("position"), global_position)
	facing = JsonUtil.array_to_vec2(data.get("facing"), Vector2.DOWN)
	health = clampi(int(data.get("health", max_health)), 1, max_health)
	velocity = Vector2.ZERO
	health_changed.emit(health, max_health)

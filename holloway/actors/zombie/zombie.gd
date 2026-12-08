class_name Zombie
extends CharacterBody2D
## A mindless, deadly zombie.
## This script owns the zombie's senses (sight, hearing), movement helpers and
## health. Behaviour lives in the state nodes under StateMachine:
##   Idle / Wander -> Investigate (heard or glimpsed something) -> Chase -> Attack
##   Chase -> Search (lost you; looks around, then loses interest) -> Wander
##   any -> Stagger (hit) -> Chase ;  any -> Dead

signal died(zombie: Zombie)

## Physics layer 1 ("world") as a bit mask: what blocks sight and sound.
const WORLD_MASK := 1

@export_group("Movement")
@export var wander_speed := 20.0
@export var investigate_speed := 34.0
@export var chase_speed := 56.0
@export var acceleration := 420.0
## Degrees per second the zombie can turn its head/body.
@export var turn_speed_deg := 260.0
@export var wander_radius := 80.0

@export_group("Senses")
@export var sight_range := 130.0
@export_range(10.0, 360.0) var sight_angle_deg := 110.0
## Always notices the player inside this radius, even from behind.
@export var proximity_radius := 20.0
## Noise radius multiplier when a wall is between the noise and the zombie.
@export_range(0.0, 1.0) var wall_muffle := 0.5
## Seconds without seeing/hearing the player before a chase turns into a search.
@export var lose_track_time := 2.5

@export_group("Combat")
@export var max_health := 3
@export var attack_range := 14.0
@export var attack_damage := 34
@export var attack_windup := 0.45
@export var attack_recover := 0.6

## Name of the state to start in (set by ZombieSpawn). Empty = StateMachine default.
var start_state: StringName = &""
## Stable id for saving ("chunk_0_1/Z1"). Empty for zombies not spawned by a chunk.
var spawn_id := ""
## Frozen zombies stand still and ignore everything (cutscenes). While
## Game.cinematic is on, every zombie is frozen automatically; cutscenes
## "release" the ones they want to act.
var frozen := false

var health := 3
var dead := false
var facing := Vector2.DOWN
var home_position := Vector2.ZERO
var player: Player
## Updated every physics frame. States read these instead of re-checking.
var sees_player := false
var last_known_player_pos := Vector2.ZERO
var time_since_contact := INF

@onready var nav: NavigationAgent2D = $NavAgent
@onready var fsm: StateMachine = $StateMachine
@onready var visual: ZombieVisual = $Visual


func _ready() -> void:
	add_to_group("zombies")
	add_to_group("noise_listeners")
	add_to_group("streamed_actors")
	health = max_health
	home_position = global_position
	facing = Vector2.RIGHT.rotated(randf() * TAU)
	# The StateMachine is still waiting for our `ready` signal, so we can
	# change which state it starts in here.
	if start_state != &"" and fsm.states.has(start_state):
		fsm.initial_state = fsm.states[start_state]
	Game.cinematic_changed.connect(set_frozen)
	if Game.cinematic:
		set_frozen(true)


func _physics_process(delta: float) -> void:
	if dead:
		return
	if frozen:
		visual.update_visual(facing, velocity)
		return
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Player
	sees_player = can_see_player()
	if sees_player:
		last_known_player_pos = player.global_position
		time_since_contact = 0.0
	else:
		time_since_contact += delta
	visual.update_visual(facing, velocity)


# --- Senses -----------------------------------------------------------------

func can_see_player() -> bool:
	if player == null or player.is_dead:
		return false
	var to_player := player.global_position - global_position
	var dist := to_player.length()
	if dist <= proximity_radius:
		return true
	if dist > sight_range * player.get_visibility():
		return false
	if absf(rad_to_deg(facing.angle_to(to_player))) > sight_angle_deg * 0.5:
		return false
	return has_line_of_sight(player.global_position)


## True if no wall is between us and the point (eye height on both ends).
func has_line_of_sight(point: Vector2) -> bool:
	var eye := Vector2(0, -8)
	var query := PhysicsRayQueryParameters2D.create(global_position + eye, point + eye, WORLD_MASK)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()


## Called by NoiseBus for every noise in the world.
func hear_noise(origin: Vector2, radius: float, source: Node) -> void:
	if dead or frozen or source == self:
		return
	var reach := radius
	if not has_line_of_sight(origin):
		reach *= wall_muffle
	if global_position.distance_to(origin) > reach:
		return
	if source is Player:
		# Hearing the player keeps a chase alive even without line of sight.
		last_known_player_pos = origin
		time_since_contact = 0.0
	var state := fsm.current as ZombieState
	if state:
		state.on_noise(origin, radius)


func distance_to_player() -> float:
	return global_position.distance_to(player.global_position) if player else INF


# --- Movement helpers (called by states) -----------------------------------

## Steer toward a point using navigation; walks straight at it when the way
## is clear (stops the path hugging corners when close).
func move_toward_point(point: Vector2, speed: float, delta: float) -> void:
	var next := _next_step_toward(point)
	var dir := global_position.direction_to(next)
	if dir != Vector2.ZERO:
		turn_toward(dir, delta)
	velocity = velocity.move_toward(dir * speed, acceleration * delta)
	move_and_slide()


func stop_moving(delta: float) -> void:
	velocity = velocity.move_toward(Vector2.ZERO, acceleration * delta)
	move_and_slide()


func turn_toward(dir: Vector2, delta: float) -> void:
	if dir == Vector2.ZERO:
		return
	var max_step := deg_to_rad(turn_speed_deg) * delta
	facing = facing.rotated(clampf(facing.angle_to(dir), -max_step, max_step))


func face_point(point: Vector2, delta: float) -> void:
	turn_toward(global_position.direction_to(point), delta)


func has_arrived(point: Vector2, tolerance := 8.0) -> bool:
	return global_position.distance_to(point) <= tolerance


## A random reachable point near home, snapped onto the navmesh.
func random_wander_point() -> Vector2:
	var p := home_position + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(16.0, wander_radius)
	if _nav_ready():
		return NavigationServer2D.map_get_closest_point(nav.get_navigation_map(), p)
	return p


func _next_step_toward(point: Vector2) -> Vector2:
	if global_position.distance_to(point) < 48.0 and has_line_of_sight(point):
		return point
	if not _nav_ready():
		return point
	# Only re-path when the target has moved a bit; path queries aren't free.
	if nav.target_position.distance_squared_to(point) > 36.0:
		nav.target_position = point
	if nav.is_navigation_finished():
		return point
	return nav.get_next_path_position()


## The navigation map is empty on the very first physics frame(s).
func _nav_ready() -> bool:
	return NavigationServer2D.map_get_iteration_id(nav.get_navigation_map()) > 0


# --- Damage -----------------------------------------------------------------

func take_hit(damage: int, from_position: Vector2, knockback: float) -> void:
	if dead:
		return
	health -= damage
	visual.flash_hit()
	Audio.play_at("hit", global_position, -2.0, randf_range(0.9, 1.1))
	last_known_player_pos = from_position
	time_since_contact = 0.0
	if health <= 0:
		fsm.transition_to(&"Dead")
	else:
		var push := (global_position - from_position).normalized() * knockback
		fsm.transition_to(&"Stagger", {"knockback": push})


## Called by the Dead state.
func die() -> void:
	dead = true
	velocity = Vector2.ZERO
	sees_player = false
	remove_from_group("zombies")
	remove_from_group("noise_listeners")
	$CollisionShape2D.set_deferred("disabled", true)
	z_index = -1  # corpses draw under the living
	visual.play_death()
	if spawn_id != "":
		Game.set_object_state(spawn_id, "dead", true)
	died.emit(self)


func set_frozen(on: bool) -> void:
	if dead:
		return
	frozen = on
	fsm.set_physics_process(not on)
	if on:
		velocity = Vector2.ZERO
		visual.set_telegraph(false)


## Points the zombie straight at the player (cutscene release, scripted ambushes).
func hunt_player() -> void:
	set_frozen(false)
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Player
	if player:
		last_known_player_pos = player.global_position
		time_since_contact = 0.0
	fsm.transition_to(&"Chase", {"notice": true})


## True while actively hunting (used e.g. to block saving at safe spots).
func is_hunting() -> bool:
	return not dead and fsm.current_name() in [&"Chase", &"Attack", &"Investigate"]

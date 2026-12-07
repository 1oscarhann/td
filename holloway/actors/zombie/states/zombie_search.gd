extends ZombieState
## Lost the player: walk to the last known spot, look around for a few
## seconds, then lose interest and start wandering from wherever it ended up.

const LOOK_TIME_MIN := 3.0
const LOOK_TIME_MAX := 5.0
const GIVE_UP_WALKING := 8.0

var _point := Vector2.ZERO
var _arrived := false
var _walk_timer := 0.0
var _look_timer := 0.0
var _glance_timer := 0.0
var _glance_dir := Vector2.DOWN


func enter(msg: Dictionary) -> void:
	_point = msg.get("point", zombie.global_position)
	_arrived = false
	_walk_timer = GIVE_UP_WALKING
	_look_timer = randf_range(LOOK_TIME_MIN, LOOK_TIME_MAX)
	_glance_timer = 0.0


func physics_update(delta: float) -> void:
	if check_for_player():
		return
	if not _arrived:
		zombie.move_toward_point(_point, zombie.investigate_speed, delta)
		_walk_timer -= delta
		_arrived = zombie.has_arrived(_point, 10.0) or _walk_timer <= 0.0
		return
	zombie.stop_moving(delta)
	_glance_timer -= delta
	if _glance_timer <= 0.0:
		_glance_timer = randf_range(0.7, 1.2)
		_glance_dir = Vector2.RIGHT.rotated(randf() * TAU)
	zombie.turn_toward(_glance_dir, delta)
	_look_timer -= delta
	if _look_timer <= 0.0:
		zombie.home_position = zombie.global_position  # mindless: it just drifts on from here
		machine.transition_to(&"Wander")

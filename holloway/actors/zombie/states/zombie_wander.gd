extends ZombieState
## Shuffles to a random point near home, then idles.

const GIVE_UP_TIME := 8.0  # don't walk into a wall forever if the point is unreachable

var _target := Vector2.ZERO
var _timer := 0.0


func enter(_msg: Dictionary) -> void:
	_target = zombie.random_wander_point()
	_timer = GIVE_UP_TIME


func physics_update(delta: float) -> void:
	if check_for_player():
		return
	zombie.move_toward_point(_target, zombie.wander_speed, delta)
	_timer -= delta
	if zombie.has_arrived(_target) or _timer <= 0.0:
		machine.transition_to(&"Idle")

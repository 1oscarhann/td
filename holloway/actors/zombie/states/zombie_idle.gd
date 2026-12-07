extends ZombieState
## Standing around, swaying. Wanders off after a while.

var _timer := 0.0


func enter(_msg: Dictionary) -> void:
	_timer = randf_range(1.5, 4.5)


func physics_update(delta: float) -> void:
	if check_for_player():
		return
	zombie.stop_moving(delta)
	_timer -= delta
	if _timer <= 0.0:
		machine.transition_to(&"Wander")

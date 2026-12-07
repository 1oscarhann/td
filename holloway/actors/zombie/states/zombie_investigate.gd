extends ZombieState
## Alerted by a noise: stops, turns toward it, then goes to look.
## New noises while investigating redirect it to the newest one.

const REACT_TIME := 0.5  # the "huh?" beat before it starts moving
const GIVE_UP_TIME := 10.0

var _point := Vector2.ZERO
var _react := 0.0
var _timer := 0.0


func enter(msg: Dictionary) -> void:
	_point = msg.get("point", zombie.global_position)
	_react = REACT_TIME
	_timer = GIVE_UP_TIME


func physics_update(delta: float) -> void:
	if check_for_player():
		return
	if _react > 0.0:
		_react -= delta
		zombie.stop_moving(delta)
		zombie.face_point(_point, delta)
		return
	zombie.move_toward_point(_point, zombie.investigate_speed, delta)
	_timer -= delta
	if zombie.has_arrived(_point, 12.0) or _timer <= 0.0:
		machine.transition_to(&"Search", {"point": _point})


func on_noise(origin: Vector2, _radius: float) -> void:
	_point = origin
	_timer = GIVE_UP_TIME

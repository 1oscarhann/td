extends ZombieState
## Knocked back by a hit. Being hit makes it hunt you.

const STAGGER_TIME := 0.35

var _timer := 0.0


func enter(msg: Dictionary) -> void:
	_timer = STAGGER_TIME
	zombie.velocity = msg.get("knockback", Vector2.ZERO)


func physics_update(delta: float) -> void:
	zombie.velocity = zombie.velocity.move_toward(Vector2.ZERO, 700.0 * delta)
	zombie.move_and_slide()
	_timer -= delta
	if _timer <= 0.0:
		machine.transition_to(&"Chase", {"notice": false})


func on_noise(_origin: Vector2, _radius: float) -> void:
	pass

class_name ZombieState
extends State
## Shared helpers for zombie states. `zombie` is the Zombie that owns us.

@onready var zombie: Zombie = owner


## Default reaction to a noise: go and check it out.
## States that shouldn't be distracted (Chase, Attack, Dead...) override this.
func on_noise(origin: Vector2, _radius: float) -> void:
	machine.transition_to(&"Investigate", {"point": origin})


## Switches to Chase if the player is in view. Returns true if it did.
func check_for_player() -> bool:
	if zombie.sees_player:
		machine.transition_to(&"Chase", {"notice": true})
		return true
	return false

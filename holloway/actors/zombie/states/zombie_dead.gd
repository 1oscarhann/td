extends ZombieState
## Final state. The corpse stays until its chunk unloads; it won't respawn
## because Zombie.die() records it in Game.world_state (saved with the game).


func enter(_msg: Dictionary) -> void:
	zombie.die()


func on_noise(_origin: Vector2, _radius: float) -> void:
	pass

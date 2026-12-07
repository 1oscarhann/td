class_name ZombieSpawn
extends Marker2D
## Where a chunk spawns a zombie when it streams in. The zombie's save id is
## "<chunk name>/<this node's name>", so keep marker names unique per chunk
## and don't rename them after shipping (old saves would lose track).

const ZOMBIE_SCENE := preload("res://actors/zombie/zombie.tscn")

## State to start in: Idle or Wander.
@export var start_state: StringName = &"Idle"


func spawn(into: Node, id: String) -> Zombie:
	var zombie: Zombie = ZOMBIE_SCENE.instantiate()
	zombie.spawn_id = id
	zombie.start_state = start_state
	# `into` (World/Actors) sits at the origin, so local == global here.
	zombie.position = global_position
	into.add_child(zombie)
	return zombie

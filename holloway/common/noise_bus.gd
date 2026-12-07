class_name NoiseBus
## Gameplay "noise" (not audio). Anything in the "noise_listeners" group gets
## hear_noise(origin, radius, source) called on it. The radius is how far the
## noise carries; each listener decides whether it actually heard it
## (zombies, for example, halve the radius when a wall is in the way).
##
## Usage: NoiseBus.emit(get_tree(), global_position, 180.0, self)


static func emit(tree: SceneTree, origin: Vector2, radius: float, source: Node = null) -> void:
	if radius <= 0.0:
		return
	tree.call_group("noise_listeners", "hear_noise", origin, radius, source)
	# The debug overlay draws a ring for every noise while F3 is on.
	tree.call_group("noise_debug", "on_noise", origin, radius)

extends ZombieState
## Wind up (telegraphed: the body turns red), strike once, recover.
## Step out of range during the wind-up and the strike misses.

const HIT_LEEWAY := 6.0  # extra range for the strike itself

var _timer := 0.0
var _struck := false


func enter(_msg: Dictionary) -> void:
	_timer = 0.0
	_struck = false
	zombie.visual.set_telegraph(true)


func exit() -> void:
	zombie.visual.set_telegraph(false)


func physics_update(delta: float) -> void:
	_timer += delta
	zombie.stop_moving(delta)
	if zombie.player:
		zombie.face_point(zombie.player.global_position, delta)
	if not _struck and _timer >= zombie.attack_windup:
		_struck = true
		zombie.visual.set_telegraph(false)
		if zombie.player and not zombie.player.is_dead \
				and zombie.distance_to_player() <= zombie.attack_range + HIT_LEEWAY:
			zombie.player.take_damage(zombie.attack_damage, zombie.global_position)
	if _timer >= zombie.attack_windup + zombie.attack_recover:
		if zombie.sees_player:
			machine.transition_to(&"Chase")
		else:
			machine.transition_to(&"Search", {"point": zombie.last_known_player_pos})


func on_noise(_origin: Vector2, _radius: float) -> void:
	pass

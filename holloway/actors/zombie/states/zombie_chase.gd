extends ZombieState
## Hunting the player. Heads for where it last saw/heard them; attacks when
## close; gives up into Search when it loses track for too long.

const NOTICE_TIME := 0.35  # beat between spotting you and lunging after you

var _notice := 0.0


func enter(msg: Dictionary) -> void:
	_notice = NOTICE_TIME if msg.get("notice", false) else 0.0
	if msg.get("notice", false):
		Audio.play_at("zombie_groan", zombie.global_position, -4.0, randf_range(0.85, 1.1))


func physics_update(delta: float) -> void:
	var player := zombie.player
	if player == null or player.is_dead:
		machine.transition_to(&"Search", {"point": zombie.last_known_player_pos})
		return
	if _notice > 0.0:
		_notice -= delta
		zombie.stop_moving(delta)
		zombie.face_point(player.global_position, delta)
		return
	if zombie.time_since_contact > zombie.lose_track_time:
		machine.transition_to(&"Search", {"point": zombie.last_known_player_pos})
		return
	if zombie.sees_player and zombie.distance_to_player() <= zombie.attack_range:
		machine.transition_to(&"Attack")
		return
	var target := player.global_position if zombie.sees_player else zombie.last_known_player_pos
	zombie.move_toward_point(target, zombie.chase_speed, delta)


func on_noise(_origin: Vector2, _radius: float) -> void:
	pass  # Zombie.hear_noise already updated last_known_player_pos for player noises.

extends Control
## F3 (debug builds): draws noise rings, zombie vision cones + states and some
## stats. Lives on the HUD layer so the darkness doesn't hide it.

const RING_LIFE := 0.6
const STATE_COLORS := {
	&"Idle": Color(0.6, 0.6, 0.6), &"Wander": Color(0.5, 0.8, 0.5),
	&"Investigate": Color(1.0, 0.85, 0.3), &"Chase": Color(1.0, 0.3, 0.25),
	&"Attack": Color(1.0, 0.0, 0.4), &"Search": Color(0.9, 0.55, 0.2),
	&"Stagger": Color(0.8, 0.8, 1.0), &"Dead": Color(0.3, 0.3, 0.3),
}

var _rings: Array = []  # of {pos, radius, age}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group("noise_debug")
	visible = Game.debug_enabled
	Game.debug_toggled.connect(func(on: bool) -> void: visible = on)


## Called through NoiseBus for every noise.
func on_noise(origin: Vector2, radius: float) -> void:
	if visible:
		_rings.append({"pos": origin, "radius": radius, "age": 0.0})


func _process(delta: float) -> void:
	if not visible:
		_rings.clear()
		return
	for ring in _rings:
		ring["age"] += delta
	_rings = _rings.filter(func(r: Dictionary) -> bool: return r["age"] < RING_LIFE)
	queue_redraw()


func _draw() -> void:
	var xf := get_viewport().get_canvas_transform()
	var font := ThemeDB.fallback_font
	for ring in _rings:
		var age: float = ring["age"]
		var radius: float = ring["radius"]
		var pos: Vector2 = ring["pos"]
		draw_arc(xf * pos, radius * xf.get_scale().x, 0.0, TAU, 48, Color(0.4, 0.8, 1.0, 1.0 - age / RING_LIFE), 1.0)
	var count := 0
	for node in get_tree().get_nodes_in_group("streamed_actors"):
		var z := node as Zombie
		if z == null:
			continue
		count += 1
		var p := xf * z.global_position
		var state: StringName = z.fsm.current_name()
		var color: Color = STATE_COLORS.get(state, Color.WHITE)
		if not z.dead:
			var half := deg_to_rad(z.sight_angle_deg * 0.5)
			var reach := z.sight_range
			draw_line(p, p + z.facing.rotated(-half) * reach, Color(color, 0.35), 1.0)
			draw_line(p, p + z.facing.rotated(half) * reach, Color(color, 0.35), 1.0)
		draw_string(font, p + Vector2(-16, -26), String(state), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, color)
	var player := get_tree().get_first_node_in_group("player") as Player
	var lines := [
		"FPS %d" % Engine.get_frames_per_second(),
		"chapter %d  objective '%s'" % [ChapterManager.current_index + 1, ChapterManager.current_objective_id],
		"zombies %d" % count,
	]
	if player:
		lines.append("player %v  hp %d" % [player.global_position.round(), player.health])
	for i in lines.size():
		draw_string(font, Vector2(4, size.y - 40 + i * 10), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.7, 1.0, 0.7))

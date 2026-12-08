class_name ScriptedPath
extends RefCounted
## A list of points an actor walks along under script control (cutscenes).
## The actor asks step() for a direction every physics frame and moves itself,
## so it animates exactly like normal walking. Has a time limit: an actor that
## gets stuck on something is snapped to the end instead of hanging a cutscene.

const ARRIVE_DISTANCE := 3.0

var points: PackedVector2Array
var speed: float
var _final := Vector2.ZERO
var _time_left := 0.0


func _init(p_points: PackedVector2Array, p_speed: float, from: Vector2) -> void:
	points = p_points.duplicate()
	speed = maxf(p_speed, 1.0)
	_final = points[-1] if not points.is_empty() else from
	var length := 0.0
	var prev := from
	for p in points:
		length += prev.distance_to(p)
		prev = p
	_time_left = length / speed * 1.5 + 1.0


## Direction to walk this frame, or Vector2.ZERO once the end is reached.
func step(from: Vector2, delta: float) -> Vector2:
	_time_left -= delta
	while not points.is_empty() and from.distance_to(points[0]) <= ARRIVE_DISTANCE:
		points.remove_at(0)
	if points.is_empty():
		return Vector2.ZERO
	return from.direction_to(points[0])


## True if the actor has taken far too long (stuck): snap it to final_point().
func timed_out() -> bool:
	return _time_left <= 0.0


func final_point() -> Vector2:
	return _final

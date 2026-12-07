extends Control
## Points at the current objective's ObjectiveTarget: a bobbing diamond over
## it when on screen, an arrow on the screen edge when not.
## Objectives with "marker": false in chapters.json get no marker.

const EDGE_MARGIN := 20.0
const COLOR := Color(0.95, 0.85, 0.5, 0.9)
const OUTLINE := Color(0, 0, 0, 0.8)

var _target: Node2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	_target = _find_target()
	queue_redraw()


func _find_target() -> Node2D:
	var objective := ChapterManager.get_current_objective()
	var id: String = objective.get("id", "")
	if id == "" or not objective.get("marker", true) or Game.is_input_locked():
		return null
	for node in get_tree().get_nodes_in_group("objective_targets"):
		if node.get("objective_id") == id:
			return node
	return null


func _draw() -> void:
	if _target == null:
		return
	# World position -> screen (canvas) position via the camera transform.
	var screen_pos := get_viewport().get_canvas_transform() * (_target.global_position + Vector2(0, -14))
	var rect := get_viewport_rect().grow(-EDGE_MARGIN)
	if rect.has_point(screen_pos):
		var bob := sin(Time.get_ticks_msec() / 250.0) * 2.0
		_draw_diamond(screen_pos + Vector2(0, bob), 4.0)
	else:
		var center := rect.get_center()
		var dir := (screen_pos - center).normalized()
		_draw_arrow(_edge_point(center, dir, rect), dir)


func _draw_diamond(p: Vector2, r: float) -> void:
	var pts := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)])
	draw_colored_polygon(pts, COLOR)
	pts.append(pts[0])
	draw_polyline(pts, OUTLINE, 1.0)


func _draw_arrow(p: Vector2, dir: Vector2) -> void:
	var side := dir.orthogonal()
	var pts := PackedVector2Array([p + dir * 7.0, p - dir * 4.0 + side * 5.0, p - dir * 4.0 - side * 5.0])
	draw_colored_polygon(pts, COLOR)
	pts.append(pts[0])
	draw_polyline(pts, OUTLINE, 1.0)


## Where a ray from c in direction d leaves rect r.
func _edge_point(c: Vector2, d: Vector2, r: Rect2) -> Vector2:
	var t := INF
	if d.x > 0.0:
		t = minf(t, (r.end.x - c.x) / d.x)
	elif d.x < 0.0:
		t = minf(t, (r.position.x - c.x) / d.x)
	if d.y > 0.0:
		t = minf(t, (r.end.y - c.y) / d.y)
	elif d.y < 0.0:
		t = minf(t, (r.position.y - c.y) / d.y)
	return c + d * (t if t != INF else 0.0)

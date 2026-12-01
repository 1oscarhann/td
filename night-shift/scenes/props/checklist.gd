class_name ShiftChecklist
extends Node2D
## The NIGHT SHIFT CHECKLIST: a laminated sheet pinned on the wall by the till.
## Walk up to it and press E (interact) to read it full-screen: the controls,
## written as a staff checklist (from the real InputMap: see Controls). E or
## Esc puts it back. The game pauses while you read.
## Root: on the floor under it.

const READER := preload("res://scenes/ui/checklist_view.gd")

var requires_two_hands := false
var progress := 0.0
var _view = null


func _ready() -> void:
	z_index = -1
	var area := Area2D.new()
	area.collision_layer = GameState.LAYER_INTERACT
	area.collision_mask = GameState.LAYER_PLAYER
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(26, 44)
	shape.shape = rect
	shape.position = Vector2(0, -22)
	area.add_child(shape)
	add_child(area)
	add_to_group("checklist")
	queue_redraw()


func can_interact() -> bool:
	return _view == null or not is_instance_valid(_view) or not _view.visible


func get_progress() -> float:
	return 0.0


func get_interact_point() -> Vector2:
	return global_position + Vector2(0, -30)


func get_prompt_point() -> Vector2:
	return global_position + Vector2(0, -52)


func interact_hold(_by: Node, _delta: float) -> void:
	open()


func interact_release() -> void:
	pass


func open() -> void:
	if _view == null or not is_instance_valid(_view):
		var ui = get_tree().current_scene.get_node_or_null("UI")
		if ui == null:
			return
		_view = READER.new()
		ui.add_child(_view)
	_view.open()
	AudioDirector.play_ui("click", -16.0)


func is_reading() -> bool:
	return _view != null and is_instance_valid(_view) and _view.visible


func _draw() -> void:
	# A laminated A4 sheet on the wall, a drawing pin at the top, a shine.
	var y0 := -44.0
	draw_rect(Rect2(-8, y0, 16, 22), Color(0.88, 0.87, 0.8))
	draw_rect(Rect2(-8, y0, 16, 3), Color(0.82, 0.22, 0.16))          # the header bar
	for k in 5:
		draw_line(Vector2(-6, y0 + 6 + k * 3.2), Vector2(4 - (k % 2) * 3, y0 + 6 + k * 3.2), Color(0.35, 0.35, 0.36), 1.0)
	draw_line(Vector2(3, y0 + 1), Vector2(7, y0 + 9), Color(1, 1, 1, 0.5), 1.0)   # the laminate's shine
	draw_circle(Vector2(0, y0 - 1), 1.5, Color(0.2, 0.45, 0.85))

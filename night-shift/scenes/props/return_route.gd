class_name ReturnRoute
extends Node2D
## Where a trip back up comes out in the shop (never the stairs you went down):
##   hatch:   a service hatch in the storeroom floor (trip 1)
##   ladder:  a ladder ending behind the counter (trip 2)
##   freezer: the chest freezer's lid, from inside (trip 3)
## Closed and easy to miss until you've come out of it; then it's left open.
## Never explained. Root: on the floor.

@export var kind := "hatch"
@export var trip := 1
var used := false


func _ready() -> void:
	z_index = 1
	add_to_group("return_routes")
	queue_redraw()


func come_out() -> void:
	used = true
	match kind:
		"hatch":
			AudioDirector.play_at("clunk", global_position, -4.0, 0.05, 500.0, 0.8)
			AudioDirector.play_at("creak", global_position, -8.0, 0.1, 500.0, 0.6)
		"ladder":
			AudioDirector.play_at("step", global_position, -6.0, 0.1, 400.0, 1.2)
			AudioDirector.play_at("creak", global_position, -10.0, 0.1, 400.0, 0.9)
		"freezer":
			AudioDirector.play_at("clunk", global_position + Vector2(0, -18), -2.0, 0.05, 600.0, 1.3)
	queue_redraw()


func _draw() -> void:
	var dark := Color(0.04, 0.04, 0.05)
	var steel := Color(0.34, 0.35, 0.37)
	match kind:
		"hatch":
			# A square hatch flush with the floor: a thin seam when shut, the lid
			# up against nothing and a ladder top showing when it's been used.
			if used:
				draw_rect(Rect2(-10, -1, 20, 2), dark)
				draw_line(Vector2(-10, -1), Vector2(-14, -22), steel, 2.0)        # the lid, up
				draw_line(Vector2(-6, 0), Vector2(-6, -8), steel, 1.0)
				draw_line(Vector2(4, 0), Vector2(4, -8), steel, 1.0)
				draw_line(Vector2(-6, -4), Vector2(4, -4), steel, 1.0)
			else:
				draw_line(Vector2(-10, -1), Vector2(10, -1), Color(0.2, 0.2, 0.21), 1.0)
				draw_rect(Rect2(-1, -2, 2, 1), steel)
		"ladder":
			# Behind the counter: a ladder's top rails poking up out of the floor.
			if used:
				draw_rect(Rect2(-8, -1, 16, 2), dark)
				draw_line(Vector2(-5, 0), Vector2(-5, -18), steel, 1.0)
				draw_line(Vector2(5, 0), Vector2(5, -18), steel, 1.0)
				for y in [-5, -10, -15]:
					draw_line(Vector2(-5, y), Vector2(5, y), steel, 1.0)
			else:
				draw_line(Vector2(-8, -1), Vector2(8, -1), Color(0.2, 0.2, 0.21), 1.0)
		"freezer":
			# (The freezer itself is the hiding spot; this is its lid left up.)
			if used:
				draw_line(Vector2(-14, -18), Vector2(-18, -36), Color(0.75, 0.77, 0.8), 2.0)

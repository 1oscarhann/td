class_name LowBeam
extends Node2D
## A low beam hanging from the ceiling just inside a tight door (zone 2): a
## concrete lintel on a steel bearer, 48 px off the floor. You walk under it
## standing; the Thing has to fold right down. It hides the hiding spot behind
## it from anything in the doorway (the tiles do the blocking; this is just
## what you see, drawn over them so it reads as a beam, not more wall).
## The node sits at the beam's bottom-left corner.

@export var size := Vector2(32, 64)


func _ready() -> void:
	z_as_relative = false
	z_index = 1                      # over the wall tiles it covers


func _draw() -> void:
	var w := size.x
	var h := size.y
	var concrete := Color(0.24, 0.23, 0.22)
	var dark := Color(0.13, 0.12, 0.12)
	# Concrete: the shuttering lines and a stain running down.
	draw_rect(Rect2(0, -h, w, h), concrete)
	for yy in range(int(-h) + 6, -10, 7):
		draw_line(Vector2(0, yy), Vector2(w, yy), Color(0.2, 0.19, 0.18), 1.0)
	draw_rect(Rect2(w * 0.6, -h, 3, h - 10), Color(0.19, 0.17, 0.15, 0.7))
	# Its shadow on the wall either side (it stands proud of the back wall).
	draw_rect(Rect2(-3, -h, 3, h), Color(0, 0, 0, 0.35))
	draw_rect(Rect2(w, -h, 3, h), Color(0, 0, 0, 0.35))
	# The steel bearer along the bottom: a flange with bolts.
	draw_rect(Rect2(-3, -10, w + 6, 10), Color(0.3, 0.31, 0.33))
	draw_line(Vector2(-3, -10), Vector2(w + 3, -10), Color(0.45, 0.46, 0.48), 1.0)
	draw_line(Vector2(-3, -4), Vector2(w + 3, -4), dark, 1.0)
	for bx in [3.0, w * 0.5, w - 3.0]:
		draw_rect(Rect2(bx - 1, -8, 2, 2), Color(0.5, 0.5, 0.52))
	# Hazard tape on the underside: mind your head.
	var x := -3.0
	var i := 0
	while x < w + 3.0:
		var seg := minf(4.0, w + 3.0 - x)
		draw_rect(Rect2(x, -3, seg, 3), Color(0.86, 0.68, 0.1) if i % 2 == 0 else Color(0.08, 0.08, 0.08))
		x += 4.0
		i += 1

extends Node2D
## A pipe temperature gauge: a dial on a short drop of pipe from the ceiling,
## and the reading on a little plate under it. They read 4, 11, 19, 28, 37 on
## the way down (Temperature places them). Nothing ever mentions them.

## Degrees.
var reading := 4
## Where the pipe comes down from (global y).
var ceiling_y := 0.0
## Zone 4: half swallowed by the wall (no pipe, flesh over its lower half).
var sunk := false

const PIPE := Color(0.32, 0.30, 0.28)
const PIPE_DARK := Color(0.20, 0.19, 0.18)
const RIM := Color(0.46, 0.42, 0.36)
const FACE := Color(0.78, 0.76, 0.68)
const NEEDLE := Color(0.55, 0.12, 0.08)
const SCALE_MAX := 40.0


func _ready() -> void:
	z_index = -1
	queue_redraw()


func needle_angle() -> float:
	# 0 at the bottom left, SCALE_MAX at the bottom right (a 270 degree dial).
	return deg_to_rad(lerpf(135.0, 405.0, clampf(float(reading) / SCALE_MAX, 0.0, 1.0)))


func _draw() -> void:
	var top := ceiling_y - global_position.y
	# The pipe down from the ceiling, a collar, then the dial.
	if not sunk:
		draw_rect(Rect2(-2, top, 4, -top - 5), PIPE)
		draw_rect(Rect2(-2, top, 1, -top - 5), PIPE_DARK)
	draw_rect(Rect2(-3, -8, 6, 2), RIM)
	draw_circle(Vector2.ZERO, 5.5, RIM)
	draw_circle(Vector2.ZERO, 4.5, FACE)
	for i in 5:
		var a := deg_to_rad(lerpf(135.0, 405.0, float(i) / 4.0))
		draw_rect(Rect2((Vector2(cos(a), sin(a)) * 3.6).round(), Vector2(1, 1)), PIPE_DARK)
	var na := needle_angle()
	draw_line(Vector2.ZERO, Vector2(cos(na), sin(na)) * 3.8, NEEDLE, 1.0)
	draw_rect(Rect2(-1, -1, 2, 2), PIPE_DARK)
	# The plate.
	var font := ThemeDB.fallback_font
	var txt := "%d°" % reading
	draw_rect(Rect2(-7, 7, 14, 8), Color(0.62, 0.60, 0.54))
	draw_string(font, Vector2(-7, 14), txt, HORIZONTAL_ALIGNMENT_CENTER, 14, 7, Color(0.10, 0.09, 0.08))
	if sunk:
		# The wall has grown over it: lips of tissue across its lower half.
		var pts := PackedVector2Array()
		for i in 11:
			var a := PI - float(i) / 10.0 * PI
			pts.append(Vector2(cos(a) * 12.0, 1.0 - sin(a) * 2.5 + sin(float(i) * 2.1)))
		pts.append(Vector2(12, 18))
		pts.append(Vector2(-12, 18))
		draw_colored_polygon(pts, Color(0.46, 0.13, 0.17))
		for i in range(1, 11):
			draw_line(pts[i - 1], pts[i], Color(0.78, 0.42, 0.46), 1.0)

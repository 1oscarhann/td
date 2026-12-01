extends Node2D
## One body of the flooded section's water, drawn: black, and nothing below
## the surface is ever visible (it's drawn over everything that wades in it,
## so your legs vanish at the waterline). Round 2 phase 2 adds the surface
## wobble, the shimmer where the torch hits it, the rings and the wakes.

var flood = null
var body_id := ""


func _ready() -> void:
	z_as_relative = false
	z_index = 4                        # over the player and the creatures


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if flood == null or not flood.bodies.has(body_id):
		return
	var b: Dictionary = flood.bodies[body_id]
	var s := float(b.surface)
	var x0 := float(b.x0)
	var x1 := float(b.x1)
	draw_rect(Rect2(x0, s, x1 - x0, float(b.bottom) - s), Color(0.012, 0.014, 0.018, 1.0))
	draw_line(Vector2(x0, s), Vector2(x1, s), Color(0.16, 0.17, 0.19, 1.0), 1.0)

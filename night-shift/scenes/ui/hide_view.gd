extends Control
## What you see from inside a hiding spot (screen space, under the fade).
##   shelf / pallet  the underside of the shelf across the top, floor level view
##   tarp            black, but for the gap down the middle
##   cage            the mesh, close to your face
##   stairs          the treads, black slats on a slant
##   pipe            the round mouth of the pipe, black all round
##   cupboard        the slatted door: black bars, thin lines of light
##   freezer         the lid: black, one thin crack

var kind := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_kind(k: String) -> void:
	kind = k
	visible = k != ""
	queue_redraw()


func _draw() -> void:
	var r := get_viewport_rect().size       # the 640x360 game view (not the window)
	var w := r.x
	var h := r.y
	var black := Color(0, 0, 0, 0.94)
	match kind:
		"shelf", "pallet":
			draw_rect(Rect2(0, 0, w, h * 0.34), black)
			draw_rect(Rect2(0, h * 0.34, w, 3), Color(0.10, 0.10, 0.11, 0.95))
			for i in 7:
				draw_rect(Rect2(i * w / 6.0 - 3.0, 0, 6, h * 0.36), Color(0, 0, 0, 0.97))
		"tarp":
			var gap := 46.0
			draw_rect(Rect2(0, 0, w * 0.5 - gap * 0.5, h), black)
			draw_rect(Rect2(w * 0.5 + gap * 0.5, 0, w * 0.5 - gap * 0.5, h), black)
			for i in 6:
				draw_rect(Rect2(w * 0.5 - gap * 0.5 - 4.0 - i * 3.0, 0, 3, h), Color(0, 0, 0, 0.25))
		"cage":
			draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0, 0.35))
			var step := 26.0
			var x := 0.0
			while x < w:
				draw_rect(Rect2(x, 0, 3, h), Color(0.02, 0.02, 0.02, 0.85))
				x += step
			var y := 0.0
			while y < h:
				draw_rect(Rect2(0, y, w, 3), Color(0.02, 0.02, 0.02, 0.85))
				y += step
		"stairs":
			draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0, 0.45))
			for i in 9:
				var x0 := -200.0 + i * 110.0
				draw_colored_polygon(PackedVector2Array([Vector2(x0, h), Vector2(x0 + 60, h), Vector2(x0 + 60 + h * 0.8, 0), Vector2(x0 + h * 0.8, 0)]), black)
		"pipe":
			var c := Vector2(w * 0.5, h * 0.55)
			draw_arc(c, 330.0, 0.0, TAU, 96, Color(0, 0, 0, 1), 420.0)
			draw_arc(c, 122.0, 0.0, TAU, 64, Color(0.08, 0.08, 0.08, 0.9), 6.0)
		"cupboard":
			var y := 0.0
			while y < h:
				draw_rect(Rect2(0, y, w, 15), black)
				y += 21.0
		"freezer":
			draw_rect(Rect2(0, 0, w, h * 0.52), Color(0, 0, 0, 1))
			draw_rect(Rect2(0, h * 0.52 + 3.0, w, h * 0.48), Color(0, 0, 0, 1))

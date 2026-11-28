class_name HidingSpot
extends Node2D
## A place to hide. Hold E right next to it to get in (a quick hold), E again
## to get out.
##
## Inside:
##   - the torch goes off and stays off
##   - the Wedged Thing can't see you, UNLESS it saw you go in (then it will
##     come and pull you out) or it hears you
##   - you breathe, quietly; louder as tension rises. Right next to it that's
##     enough to give you away. Hold Shift to hold your breath (max 4 s, then a
##     loud gasp it can hear across the room).
##   - If it didn't see you go in, it may stop outside for a few seconds,
##     sniffing, then move on.
##
## kind:
##   shelf     under low shelving: lie flat, the camera drops to floor level so
##             its legs go past at eye level
##   pallet    the same, under stacked pallets
##   tarp      behind a tarp hung over a frame: peek through the gap
##   cage      behind a stock cage: peek through the mesh
##   stairs    in the dark under the stairs
##   pipe      inside a drain pipe in the wall (a dead end)
##   cupboard  a boiler cupboard with a slatted door
##   freezer   the shop's chest freezer
## Root sits on the floor.

@export var kind := "shelf"
## Set while you're in it. The Thing reads `seen_going_in`.
var occupied := false
var seen_going_in := false
var requires_two_hands := false
var progress := 0.0
const ENTER_TIME := 0.3

## While you're inside: hidden player sprite (enclosed kinds) or drawn over you.
const ENCLOSED := ["pipe", "cupboard", "freezer"]


func _ready() -> void:
	add_to_group("hiding_spots")
	var area := Area2D.new()
	area.collision_layer = GameState.LAYER_INTERACT
	area.collision_mask = GameState.LAYER_PLAYER
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(28, 40)
	shape.shape = rect
	shape.position = Vector2(0, -20)
	area.add_child(shape)
	add_child(area)
	# Drawn over you when you're inside (you're behind / under it).
	z_as_relative = false
	z_index = 3 if kind in ["shelf", "pallet", "tarp", "cage", "stairs"] else -3
	queue_redraw()


func can_interact() -> bool:
	return not occupied


func get_progress() -> float:
	return progress


func get_interact_point() -> Vector2:
	return global_position + Vector2(0, -16)


func get_prompt_point() -> Vector2:
	return global_position + Vector2(0, -44)


func interact_hold(by: Node, delta: float) -> void:
	if occupied:
		return
	progress += delta / ENTER_TIME
	if progress >= 1.0:
		progress = 0.0
		by.hide_in(self)


func interact_release() -> void:
	progress = 0.0


## Where you are while hidden.
func hide_point() -> Vector2:
	return global_position


func is_enclosed() -> bool:
	return kind in ENCLOSED


func set_occupied(on: bool, seen := false) -> void:
	occupied = on
	seen_going_in = seen if on else false
	queue_redraw()


func _draw() -> void:
	var metal := Color(0.36, 0.37, 0.39)
	var dark := Color(0.05, 0.05, 0.06)
	match kind:
		"shelf":
			# Low steel shelving: two shelves, stock on top, a gap under the bottom one.
			draw_rect(Rect2(-22, -26, 2, 26), metal)
			draw_rect(Rect2(20, -26, 2, 26), metal)
			draw_rect(Rect2(-22, -26, 44, 2), metal)
			draw_rect(Rect2(-22, -13, 44, 2), metal)
			for i in 4:
				draw_rect(Rect2(-19 + i * 10, -36, 8, 10), Color(0.47, 0.37, 0.23))
			if occupied:
				draw_rect(Rect2(-20, -11, 40, 11), Color(0, 0, 0, 0.35))   # you, in the dark under it
		"pallet":
			for j in 4:
				var y := -6.0 - j * 7.0
				draw_rect(Rect2(-20, y, 40, 2), Color(0.40, 0.30, 0.18))
				for i in 3:
					draw_rect(Rect2(-19 + i * 17, y + 2, 4, 4), Color(0.28, 0.20, 0.12))
			draw_rect(Rect2(-20, -36, 40, 2), Color(0.40, 0.30, 0.18))
			draw_rect(Rect2(-20, -2, 40, 2), dark)
		"tarp":
			draw_rect(Rect2(-16, -44, 2, 44), metal)
			draw_rect(Rect2(14, -44, 2, 44), metal)
			draw_rect(Rect2(-16, -44, 32, 2), metal)
			var sheet := Color(0.26, 0.30, 0.24)
			draw_colored_polygon(PackedVector2Array([Vector2(-15, -42), Vector2(15, -42), Vector2(16, -1), Vector2(2, -2), Vector2(-1, -4), Vector2(-16, -1)]), sheet)
			for i in 4:
				draw_line(Vector2(-11 + i * 7, -42), Vector2(-12 + i * 7.5, -2), sheet.darkened(0.3), 1.0)
			draw_line(Vector2(0, -38), Vector2(1, -4), Color(0.02, 0.02, 0.02), 1.0)   # the gap
		"cage":
			var wire := Color(0.46, 0.47, 0.48)
			draw_rect(Rect2(-14, -42, 28, 42), Color(0.04, 0.04, 0.05, 0.5))
			for i in 8:
				draw_line(Vector2(-14 + i * 4, -42), Vector2(-14 + i * 4, 0), wire, 1.0)
			for j in 6:
				draw_line(Vector2(-14, -42 + j * 8), Vector2(14, -42 + j * 8), wire, 1.0)
		"stairs":
			# A flight going up into the dark: the space under it.
			var stringer := Color(0.30, 0.30, 0.32)
			draw_line(Vector2(-22, 0), Vector2(18, -44), stringer, 3.0)
			for i in 6:
				var p := Vector2(-18 + i * 6.5, -4 - i * 7.0)
				draw_rect(Rect2(p, Vector2(8, 2)), Color(0.42, 0.41, 0.39))
			draw_rect(Rect2(-18, -14, 14, 14), Color(0.02, 0.02, 0.025, 0.7))
		"pipe":
			# A drain pipe end in the wall at floor level, big enough to crawl into.
			draw_circle(Vector2(0, -12), 13.0, Color(0.30, 0.29, 0.27))
			draw_circle(Vector2(0, -12), 10.0, Color(0.015, 0.015, 0.02))
			draw_arc(Vector2(0, -12), 13.0, PI, TAU, 16, Color(0.42, 0.40, 0.36), 1.0)
		"cupboard":
			draw_rect(Rect2(-12, -46, 24, 46), Color(0.24, 0.22, 0.19))
			draw_rect(Rect2(-10, -44, 20, 42), Color(0.30, 0.27, 0.22))
			for i in 9:
				draw_rect(Rect2(-9, -41 + i * 4.5, 18, 2), Color(0.06, 0.05, 0.04))   # slats
			draw_rect(Rect2(7, -24, 2, 3), Color(0.55, 0.5, 0.35))
		"freezer":
			# The shop's chest freezer: humming once, silent now.
			draw_rect(Rect2(-18, -20, 36, 20), Color(0.80, 0.80, 0.78))
			draw_rect(Rect2(-18, -22, 36, 3), Color(0.70, 0.70, 0.68) if not occupied else Color(0.62, 0.62, 0.60))
			draw_rect(Rect2(-16, -13, 32, 1), Color(0.55, 0.55, 0.53))
			draw_rect(Rect2(10, -18, 4, 2), Color(0.35, 0.55, 0.75))

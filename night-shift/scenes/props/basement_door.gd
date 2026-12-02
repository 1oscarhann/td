class_name BasementDoor
extends Node2D
## The door at the top of the basement stairs. Every time you go back down
## from the shop it SLAMS shut behind you a few steps down: a loud slam, the
## lock clicking, then the handle rattling hard from the other side for 2-3 s,
## then silence. Never explained (the shop is empty).
## Locked, it won't open from below: climb back up and the handle won't turn
## (a short rattle, nothing said). The trips back up come out somewhere else
## (Descent): when you're back in the shop it's open again, and it's the only
## way on. The last time down, it locks for good.
## Root: the top of the stairs (the landing), centred on the stairwell.

const RATTLE_TIME := 2.6

var locked := false
## Armed: the next time you go down it slams (Descent arms it on a trip back up).
var armed := false
## The last time: it never opens again.
var for_good := false
var slams := 0
var _shake := 0.0
var _rattle_cd := 0.0
var _t := 0.0


func _ready() -> void:
	z_index = -1
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	_shake = maxf(0.0, _shake - delta)
	_rattle_cd = maxf(0.0, _rattle_cd - delta)
	if _shake > 0.0:
		queue_redraw()


## Behind you, a few steps down.
func slam(last := false) -> void:
	if locked:
		return
	locked = true
	armed = false
	for_good = last
	slams += 1
	queue_redraw()
	AudioDirector.play_at("slam", global_position + Vector2(0, -20), 6.0, 0.03, 900.0)
	_shake = 0.5
	var p = GameState.player
	if p != null:
		p.shake(2.0, 0.25)
	await get_tree().create_timer(0.55, false).timeout
	AudioDirector.play_at("lock_click", global_position + Vector2(6, -22), -2.0, 0.05, 500.0)
	if last:
		await get_tree().create_timer(0.35, false).timeout
		AudioDirector.play_at("lock_click", global_position + Vector2(6, -16), -2.0, 0.05, 500.0, 0.8)
	await get_tree().create_timer(0.7, false).timeout
	# The handle, from the other side: hard, for a few seconds. Then nothing.
	var t := 0.0
	while t < RATTLE_TIME:
		AudioDirector.play_at("rattle", global_position + Vector2(6, -20), 2.0, 0.15, 700.0, randf_range(0.9, 1.15))
		_shake = 0.15
		queue_redraw()
		var gap := randf_range(0.12, 0.3)
		await get_tree().create_timer(gap, false).timeout
		t += gap


## Tried from below: the handle won't turn.
func try_open() -> void:
	if not locked or _rattle_cd > 0.0:
		return
	_rattle_cd = 1.2
	_shake = 0.15
	AudioDirector.play_at("rattle", global_position + Vector2(6, -20), -6.0, 0.1, 400.0, 1.2)
	queue_redraw()


## A trip back up: it's open again.
func reopen() -> void:
	if for_good:
		return
	locked = false
	armed = true
	queue_redraw()


func _draw() -> void:
	var jit := Vector2(randf_range(-1, 1), 0) * (2.0 if _shake > 0.0 else 0.0)
	var frame := Color(0.22, 0.2, 0.18)
	draw_rect(Rect2(Vector2(-13, -46) + jit, Vector2(26, 46)), frame)
	if locked:
		draw_rect(Rect2(Vector2(-11, -44) + jit, Vector2(22, 44)), Color(0.34, 0.27, 0.2))
		draw_line(Vector2(-11, -30) + jit, Vector2(11, -30) + jit, Color(0.28, 0.22, 0.16), 1.0)
		draw_line(Vector2(-11, -12) + jit, Vector2(11, -12) + jit, Color(0.28, 0.22, 0.16), 1.0)
		draw_rect(Rect2(Vector2(6, -24) + jit, Vector2(3, 2)), Color(0.6, 0.6, 0.62))      # the handle
	else:
		# Open onto the dark of the stairwell, the door swung back against the wall.
		draw_rect(Rect2(Vector2(-11, -44) + jit, Vector2(22, 44)), Color(0.03, 0.03, 0.04))
		draw_rect(Rect2(Vector2(-11, -44) + jit, Vector2(4, 44)), Color(0.3, 0.24, 0.18))

class_name LeverSwitch
extends Node2D
## A heavy lever on a junction box. Switches are the game's progression: this
## one opens a door. Every switch must COST something (design doc):
##   - Two hands: the torch is forced at the floor while you pull.
##   - Noise: a heavy clunk that carries a long way. The Thing hears it.
##   - Electricity: power through the walls (GameState.switch_flipped).
##     The Cables slither towards the live circuit, i.e. towards you.
## Root sits on the floor under the box.

signal flipped(switch_id: String)

const OFF_TEX := preload("res://art/props/lever_off.tres")
const ON_TEX := preload("res://art/props/lever_on.tres")

@export var switch_id := ""
@export var pull_time := 1.6
@export var noise_radius := 320.0
## Lights out (design doc): flipping it kills the working light with this id.
@export var kills_light := ""
## Let go and the pull so far is kept (the Pump Room lever: freeze for a ring).
@export var keep_progress := false
## "lever" (a junction box) or "handle" (a door's release handle on its far
## side: rule c, no side of a door is a dead end).
@export var look := "lever"

## Pulling it is loud (the flooded section's creature hears it).
signal pulling(on: bool)

var requires_two_hands := true
var is_on := false
var progress := 0.0
var _pulling := false


func _ready() -> void:
	var area := Area2D.new()
	area.collision_layer = GameState.LAYER_INTERACT
	area.collision_mask = GameState.LAYER_PLAYER
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(32, 44)
	shape.shape = rect
	shape.position = Vector2(0, -22)
	area.add_child(shape)
	add_child(area)
	area.body_entered.connect(_on_body_entered)
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and not is_on:
		pass


func can_interact() -> bool:
	return not is_on


func get_progress() -> float:
	return progress


func get_interact_point() -> Vector2:
	return global_position + Vector2(0, -20)


func get_prompt_point() -> Vector2:
	return global_position + Vector2(0, -46)


func interact_hold(_by: Node, delta: float) -> void:
	if is_on:
		return
	if not _pulling:
		_pulling = true
		AudioDirector.play_at("creak", global_position, -8.0, 0.1, 500.0, 0.6)
		pulling.emit(true)
	progress += delta / pull_time
	if progress >= 1.0:
		_flip()


func interact_release() -> void:
	if _pulling:
		pulling.emit(false)
	_pulling = false
	if not keep_progress:
		progress = 0.0


## Rule a: its door shut again: the lever springs back and can be pulled again.
func reset_lever() -> void:
	if not is_on:
		return
	is_on = false
	progress = 0.0
	_pulling = false
	AudioDirector.play_at("clunk", global_position, -8.0, 0.1, 500.0, 1.4)
	queue_redraw()


func _flip() -> void:
	is_on = true
	progress = 0.0
	queue_redraw()
	AudioDirector.play_at("clunk", global_position, 4.0, 0.05, 900.0)
	GameState.make_noise(global_position, noise_radius, "switch")
	GameState.switch_flipped.emit(global_position)
	flipped.emit(switch_id)


func _draw() -> void:
	if look == "handle":
		# A release handle on the door frame: a red-painted lever arm.
		var steel := Color(0.4, 0.41, 0.44)
		draw_rect(Rect2(-3, -40, 6, 14), steel)
		var a := -0.9 if is_on else 0.4
		var tip := Vector2(0, -33) + Vector2(cos(a), sin(a)) * 11.0
		draw_line(Vector2(0, -33), tip, Color(0.7, 0.16, 0.12), 3.0)
		draw_circle(Vector2(0, -33), 2.0, steel)
		return
	draw_texture(ON_TEX if is_on else OFF_TEX, Vector2(-8, -38))

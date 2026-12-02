class_name HeavyDoor
extends Node2D
## A heavy service door that blocks a tunnel until a switch powers it. It grinds
## up into the ceiling and stays open. Blocks movement AND light while shut.
## Root sits on the floor; `height` is the floor-to-ceiling gap it fills.

const TEX := preload("res://art/props/heavy_door.tres")

@export var door_id := ""
@export var height := 64.0
@export var open_time := 1.6
## Timed doors (design doc): once powered, stay open this long, then grind shut.
## 0 = stays open.
@export var open_seconds := 0.0
## Hotfix rules for timed doors (no softlocks):
##  a) when it shuts, its levers reset and can be pulled again (TestLevel);
##  b) it never shuts with you in the doorway or within CLEAR_PX of it;
##  c) the side without the lever has a release handle (TestLevel);
##  d) once you've gone through (PASS_PX past it, on the far side), it stays
##     open for good.
const CLEAR_PX := 24.0
const PASS_PX := 40.0

signal closed(door_id: String)

var is_open := false
## Which side its lever is on (-1 left, 1 right, 0 none): the far side is the other.
var lever_side := 0
## Gone through: it won't shut again.
var stay_open := false
var _lift := 0.0
var _body: StaticBody2D
var _shape: CollisionShape2D
var _occluder: LightOccluder2D


func _ready() -> void:
	_body = StaticBody2D.new()
	_body.collision_layer = GameState.LAYER_WORLD
	_body.collision_mask = 0
	_shape = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(12, height)
	_shape.shape = rect
	_shape.position = Vector2(0, -height * 0.5)
	_body.add_child(_shape)
	add_child(_body)
	_occluder = LightOccluder2D.new()
	var occ := OccluderPolygon2D.new()
	occ.polygon = PackedVector2Array([Vector2(-6, -height), Vector2(6, -height), Vector2(6, 0), Vector2(-6, 0)])
	_occluder.occluder = occ
	add_child(_occluder)
	queue_redraw()


func open() -> void:
	if is_open:
		return
	is_open = true
	AudioDirector.play_at("creak", global_position + Vector2(0, -height * 0.5), 0.0, 0.0, 700.0, 0.35)
	var tw := create_tween()
	tw.tween_property(self, "_lift", height - 8.0, open_time).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_method(func(_v): queue_redraw(), 0.0, 1.0, open_time)
	await get_tree().create_timer(open_time * 0.4, false).timeout
	_shape.set_deferred("disabled", true)
	_occluder.visible = false
	var occ_poly := _occluder.occluder
	_occluder.occluder = null
	if open_seconds > 0.0:
		await get_tree().create_timer(open_seconds, false).timeout
		# Don't shut on someone in the doorway or near it: wait until it's clear.
		while not stay_open and GameState.player != null and absf(GameState.player.global_position.x - global_position.x) < CLEAR_PX \
				and absf(GameState.player.global_position.y - global_position.y) < height + 20.0:
			await get_tree().create_timer(0.2, false).timeout
		if stay_open:
			return
		AudioDirector.play_at("creak", global_position + Vector2(0, -height * 0.5), 0.0, 0.0, 700.0, 0.3)
		var shut := create_tween()
		shut.tween_property(self, "_lift", 0.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		shut.parallel().tween_method(func(_v): queue_redraw(), 0.0, 1.0, 0.5)
		await shut.finished
		AudioDirector.play_at("clunk", global_position, 2.0, 0.0, 800.0)
		_shape.set_deferred("disabled", false)
		_occluder.occluder = occ_poly
		_occluder.visible = true
		is_open = false
		closed.emit(door_id)


## Rule d: you've gone through it; it stays open for good.
func lock_open() -> void:
	stay_open = true
	if not is_open:
		open()


func _physics_process(_delta: float) -> void:
	if stay_open or open_seconds <= 0.0 or lever_side == 0 or not is_open:
		return
	var p = GameState.player
	if p != null and absf(p.global_position.y - global_position.y) < height + 20.0 \
			and (p.global_position.x - global_position.x) * float(-lever_side) > PASS_PX:
		stay_open = true                     # through it, on the far side: it stays open


func _draw() -> void:
	# The slab slides up into the ceiling; only the bottom 8 px stay visible.
	var visible_h := height - _lift
	var src := Rect2(0, _lift * TEX.get_height() / height, TEX.get_width(), visible_h * TEX.get_height() / height)
	draw_texture_rect_region(TEX, Rect2(-7, -height, 14, visible_h), src)

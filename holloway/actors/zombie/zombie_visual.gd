class_name ZombieVisual
extends Node2D
## Placeholder zombie visuals. Same deal as PlayerVisual: swap the polygons
## for sprites later and keep these functions.

const TELEGRAPH_COLOR := Color(0.85, 0.35, 0.3)

@onready var _body: Polygon2D = $Body
@onready var _facing_marker: Polygon2D = $Facing

var _base_color: Color
var _sway_time := 0.0
var _flash_tween: Tween


func _ready() -> void:
	_base_color = _body.color
	_sway_time = randf() * TAU


func update_visual(facing: Vector2, velocity: Vector2) -> void:
	_facing_marker.position = Vector2(0, -10) + facing * 5.0
	_facing_marker.rotation = facing.angle()
	# Shambling lean in the direction of travel.
	_sway_time += get_physics_process_delta_time() * (2.0 + velocity.length() * 0.08)
	_body.rotation = sin(_sway_time) * 0.06 + clampf(velocity.x * 0.004, -0.12, 0.12)


## Reddens the body while an attack is winding up, so the player can react.
func set_telegraph(on: bool) -> void:
	if _flash_tween:
		_flash_tween.kill()
	_body.color = TELEGRAPH_COLOR if on else _base_color


func flash_hit() -> void:
	if _flash_tween:
		_flash_tween.kill()
	_body.color = Color(1, 1, 1)
	_flash_tween = create_tween()
	_flash_tween.tween_property(_body, "color", _base_color, 0.2)


func play_death() -> void:
	if _flash_tween:
		_flash_tween.kill()
	_body.color = _base_color.darkened(0.45)
	_body.rotation = 0.0
	rotation = PI / 2.0
	_facing_marker.visible = false

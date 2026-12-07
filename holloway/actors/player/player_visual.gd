class_name PlayerVisual
extends Node2D
## Placeholder visuals for the player (coloured polygons).
## When the pixel art arrives, replace the Body/Facing polygons with an
## AnimatedSprite2D and re-implement these four functions; player.gd won't change.

@onready var _body: Polygon2D = $Body
@onready var _facing_marker: Polygon2D = $Facing
@onready var _swing: Polygon2D = $Swing

var _base_color: Color
var _bob_time := 0.0
var _flash_tween: Tween


func _ready() -> void:
	_base_color = _body.color
	_swing.visible = false


func update_visual(facing: Vector2, velocity: Vector2, sneaking: bool) -> void:
	# Little nub showing which way we face (8 directions).
	_facing_marker.position = Vector2(0, -9) + facing * 6.0
	_facing_marker.rotation = facing.angle()
	# Crouch: squash down. Walk: tiny bob.
	var moving := velocity.length() > 5.0
	_bob_time = _bob_time + get_physics_process_delta_time() * velocity.length() * 0.25 if moving else 0.0
	_body.position.y = -absf(sin(_bob_time)) * 1.0
	scale = Vector2(1.08, 0.78) if sneaking else Vector2.ONE


func play_attack(facing: Vector2) -> void:
	_swing.rotation = facing.angle()
	_swing.visible = true
	_swing.modulate.a = 0.9
	var tween := create_tween()
	tween.tween_property(_swing, "modulate:a", 0.0, 0.18)
	tween.tween_callback(_swing.hide)


func flash_hurt() -> void:
	if _flash_tween:
		_flash_tween.kill()
	_body.color = Color(1.0, 0.25, 0.2)
	_flash_tween = create_tween()
	_flash_tween.tween_property(_body, "color", _base_color, 0.35)


func play_death() -> void:
	if _flash_tween:
		_flash_tween.kill()
	_body.color = _base_color.darkened(0.5)
	rotation = PI / 2.0
	_facing_marker.visible = false

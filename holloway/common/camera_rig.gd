class_name CameraRig
extends Camera2D
## Follow camera with trauma-based shake. add_trauma(0..1) to shake; trauma
## decays over time and the offset comes from smooth noise (not random jitter),
## which reads as a heavy, physical shake. Cutscenes can hold trauma up with
## set_sustained_trauma().

@export var max_offset := Vector2(9.0, 6.0)
@export var trauma_decay := 1.4
@export var noise_speed := 40.0

var trauma := 0.0
var _sustained := 0.0
var _noise := FastNoiseLite.new()
var _time := 0.0
var _focus_tween: Tween


func _ready() -> void:
	_noise.seed = randi()
	_noise.frequency = 0.5


func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


## Keeps trauma from decaying below this level until set back to 0.
func set_sustained_trauma(amount: float) -> void:
	_sustained = clampf(amount, 0.0, 1.0)


## Pans the camera to look at a world point (cutscenes). It stays relative
## to the player, so keep the player still while focused elsewhere.
func focus_on(point: Vector2, duration := 1.0) -> void:
	_tween_position(point - get_parent().global_position, duration)


func clear_focus(duration := 1.0) -> void:
	_tween_position(Vector2.ZERO, duration)


func _tween_position(target: Vector2, duration: float) -> void:
	if _focus_tween:
		_focus_tween.kill()
	_focus_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_focus_tween.tween_property(self, "position", target, maxf(duration, 0.01))


func _process(delta: float) -> void:
	trauma = maxf(trauma - trauma_decay * delta, _sustained)
	if trauma <= 0.0:
		if offset != Vector2.ZERO:
			offset = Vector2.ZERO
		return
	_time += delta * noise_speed
	var shake := trauma * trauma  # squared: small trauma barely moves, big trauma really kicks
	offset = Vector2(
		max_offset.x * shake * _noise.get_noise_2d(_time, 0.0),
		max_offset.y * shake * _noise.get_noise_2d(0.0, _time)
	)

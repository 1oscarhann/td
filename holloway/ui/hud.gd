extends CanvasLayer
## In-game HUD: health, move mode, noise meter, objective text, interaction
## prompt and system toasts. The objective marker and debug overlay are
## separate child scripts.

@onready var _health_fill: ColorRect = %HealthFill
@onready var _mode: Label = %Mode
@onready var _noise_fill: ColorRect = %NoiseFill
@onready var _objective: Label = %Objective
@onready var _prompt: Label = %Prompt
@onready var _toast: Label = %Toast

var _player: Player
var _noise_level := 0.0  # 0..1, decays over time
var _toast_tween: Tween
var _health_width := 0.0
var _noise_width := 0.0


func _ready() -> void:
	_health_width = _health_fill.size.x
	_noise_width = _noise_fill.size.x
	_toast.modulate.a = 0.0
	_prompt.text = ""
	ChapterManager.objective_changed.connect(_on_objective_changed)
	Game.notification_posted.connect(show_toast)
	Game.cinematic_changed.connect(_on_cinematic_changed)
	visible = not Game.cinematic
	_on_objective_changed(ChapterManager.get_current_objective())
	_player = get_tree().get_first_node_in_group("player") as Player
	if _player:
		_player.health_changed.connect(_on_health_changed)
		_player.noise_made.connect(_on_noise_made)
		_player.move_mode_changed.connect(_on_move_mode_changed)
		_on_health_changed(_player.health, _player.max_health)
	_on_move_mode_changed(Player.MoveMode.WALK)


func _process(delta: float) -> void:
	_noise_level = maxf(_noise_level - delta * 1.5, 0.0)
	_noise_fill.size.x = _noise_width * _noise_level
	_update_prompt()


func show_toast(text: String) -> void:
	_toast.text = text
	if _toast_tween:
		_toast_tween.kill()
	_toast.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.0)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.8)


func _update_prompt() -> void:
	var target: Interactable = null
	if _player and _player.can_act():
		target = _player.get_interaction_target()
	_prompt.text = "[%s] %s" % [_key_for("interact"), target.prompt] if target else ""


func _on_health_changed(current: int, maximum: int) -> void:
	_health_fill.size.x = _health_width * float(current) / float(maxi(maximum, 1))


func _on_noise_made(radius: float) -> void:
	# 200px (sprinting) fills the meter.
	_noise_level = maxf(_noise_level, clampf(radius / 200.0, 0.0, 1.0))


func _on_move_mode_changed(mode: int) -> void:
	match mode:
		Player.MoveMode.SNEAK:
			_mode.text = "SNEAKING"
		Player.MoveMode.SPRINT:
			_mode.text = "SPRINTING"
		_:
			_mode.text = ""


func _on_cinematic_changed(on: bool) -> void:
	visible = not on


func _on_objective_changed(objective: Dictionary) -> void:
	var text: String = objective.get("text", "")
	_objective.text = "> " + text if text != "" else ""
	if text != "":
		_objective.modulate = Color(1.0, 0.9, 0.5)
		create_tween().tween_property(_objective, "modulate", Color.WHITE, 1.5)


## First key bound to an action, as text ("E").
func _key_for(action: String) -> String:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			return event.as_text_physical_keycode()
	return action

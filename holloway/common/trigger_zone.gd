class_name TriggerZone
extends Area2D
## Fires ChapterManager.fire_trigger(trigger_id) when the player walks in.
## Chapter scripts listen to ChapterManager.story_trigger and decide whether
## it matters right now, so zones themselves stay dumb.
## Collision mask should be the "player" layer (2).

@export var trigger_id := ""
## If true, only ever fires once per save (stored as a story flag).
@export var one_shot := false

## Bodies reported as entering, waiting to be confirmed: body -> physics frame.
## Physics can report an "enter" for where a body WAS when it gets teleported
## on the same frame (e.g. right after loading a save), followed by an exit
## next step. Waiting two physics frames filters those out.
var _candidates: Dictionary = {}


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	set_physics_process(false)


func _on_body_entered(body: Node2D) -> void:
	if body is Player and trigger_id != "":
		_candidates[body] = Engine.get_physics_frames()
		set_physics_process(true)


func _on_body_exited(body: Node2D) -> void:
	_candidates.erase(body)


func _physics_process(_delta: float) -> void:
	var now := Engine.get_physics_frames()
	for body in _candidates.keys():
		if not is_instance_valid(body):
			_candidates.erase(body)
		elif now - int(_candidates[body]) >= 2:
			_candidates.erase(body)
			if overlaps_body(body):
				_fire()
	if _candidates.is_empty():
		set_physics_process(false)


func _fire() -> void:
	var flag := "trigger_fired:" + trigger_id
	if one_shot:
		if ChapterManager.has_flag(flag):
			return
		ChapterManager.set_flag(flag)
	ChapterManager.fire_trigger(trigger_id)

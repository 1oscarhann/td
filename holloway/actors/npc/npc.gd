class_name Npc
extends CharacterBody2D
## A non-hostile character. Two jobs:
##  - idle chatter: talking cycles through `talk_dialogues`
##  - cutscene puppet: walk_path(), face_direction(), set_pose(), flash_hurt()
## With an actor_id, cutscenes can find it by that id, and (if persistent)
## its position, pose and facing are remembered in Game.world_state, so a
## character who walked somewhere or died stays that way across saves and
## chunk reloads.
##
## Expected children (all optional except Visual/Body):
##   Visual/Body, Visual/Facing, Visual/Weapon (pivot; points along +x), Blood, Talk

signal path_finished

@export var actor_id := ""
## Dialogue ids played in turn when the player talks to this NPC.
@export var talk_dialogues: PackedStringArray = []
## 1-based chapter numbers this NPC exists in. Empty = every chapter.
@export var only_in_chapters: PackedInt32Array = []
## Remember position / pose / facing in Game.world_state (needs actor_id).
@export var persistent := true
## Always show the weapon (soldiers). Otherwise it only shows in the "aim" pose.
@export var armed := false

## "stand", "aim", "down" (lying hurt) or "dead".
var pose := "stand"
var facing := Vector2.DOWN

var _path: ScriptedPath
var _next_line := 0
var _talk_enabled := true
var _bob_time := 0.0
var _base_color: Color
var _flash_tween: Tween

@onready var _visual: Node2D = $Visual
@onready var _body: Polygon2D = $Visual/Body
@onready var _facing_marker: Node2D = get_node_or_null("Visual/Facing")
@onready var _weapon: Node2D = get_node_or_null("Visual/Weapon")
@onready var _blood: Node2D = get_node_or_null("Blood")
@onready var _talk: Interactable = get_node_or_null("Talk")


func _ready() -> void:
	add_to_group("npcs")
	add_to_group("actors")
	if not _exists_in_chapter(ChapterManager.current_index):
		queue_free()
		return
	ChapterManager.chapter_started.connect(_on_chapter_started)
	_base_color = _body.color
	if _talk:
		_talk.interacted.connect(_on_talk)
	_restore_state()
	_apply_pose()


func _physics_process(delta: float) -> void:
	if _path:
		var dir := _path.step(global_position, delta)
		if _path.timed_out():
			global_position = _path.final_point()
			dir = Vector2.ZERO
		if dir == Vector2.ZERO:
			_path = null
			velocity = Vector2.ZERO
			_save_state()
			path_finished.emit()
		else:
			facing = dir
			velocity = dir * _path.speed
			move_and_slide()  # collision_mask is 0: scripted walks never get blocked
	_update_visual(delta)


# --- Cutscene control ---------------------------------------------------------

func walk_path(points: PackedVector2Array, speed: float) -> void:
	_path = ScriptedPath.new(points, speed, global_position)


func is_walking() -> bool:
	return _path != null


func place_at(point: Vector2) -> void:
	_path = null
	velocity = Vector2.ZERO
	global_position = point
	_save_state()


func face_direction(dir: Vector2) -> void:
	if dir != Vector2.ZERO:
		facing = dir.normalized()
		_save_state()


func set_pose(new_pose: String) -> void:
	pose = new_pose
	_apply_pose()
	_save_state()


func set_talk_enabled(on: bool) -> void:
	_talk_enabled = on
	_apply_pose()
	_save_state()


func flash_hurt() -> void:
	if _flash_tween:
		_flash_tween.kill()
	_body.color = Color(1.0, 0.25, 0.2)
	_flash_tween = create_tween()
	_flash_tween.tween_property(_body, "color", _pose_color(), 0.35)


# --- Visuals ------------------------------------------------------------------

func _apply_pose() -> void:
	var lying := pose == "down" or pose == "dead"
	_visual.rotation = PI / 2.0 if lying else 0.0
	if _flash_tween:
		_flash_tween.kill()
	_body.color = _pose_color()
	if _blood:
		_blood.visible = pose == "dead"
	if _weapon:
		_weapon.visible = (armed and not lying) or pose == "aim"
	if _facing_marker:
		_facing_marker.visible = not lying
	if _talk:
		_talk.enabled = _talk_enabled and not lying


func _pose_color() -> Color:
	return _base_color.darkened(0.45) if pose == "dead" else _base_color


func _update_visual(delta: float) -> void:
	if pose == "down" or pose == "dead":
		return
	if _facing_marker:
		_facing_marker.position = Vector2(0, -8) + facing * 5.0
		_facing_marker.rotation = facing.angle()
	if _weapon:
		_weapon.rotation = facing.angle()
	var moving := velocity.length() > 5.0
	_bob_time = _bob_time + delta * velocity.length() * 0.25 if moving else 0.0
	_body.position.y = -absf(sin(_bob_time))


# --- Chapters / talking -------------------------------------------------------

func _exists_in_chapter(index: int) -> bool:
	if only_in_chapters.is_empty():
		return true
	var number := int(ChapterManager.chapters[index].get("number", index + 1)) if index < ChapterManager.chapters.size() else 0
	return number in only_in_chapters


## The World stays loaded between chapters, so NPCs check again when one starts.
func _on_chapter_started(index: int) -> void:
	if not _exists_in_chapter(index):
		queue_free()


func _on_talk(_by: Node) -> void:
	if talk_dialogues.is_empty() or CaptionManager.is_busy():
		return
	CaptionManager.play(talk_dialogues[_next_line % talk_dialogues.size()])
	_next_line += 1


# --- Persistence --------------------------------------------------------------

func _save_state() -> void:
	if not persistent or actor_id == "":
		return
	Game.set_object_state(actor_id, "position", JsonUtil.vec2_to_array(global_position))
	Game.set_object_state(actor_id, "facing", JsonUtil.vec2_to_array(facing))
	Game.set_object_state(actor_id, "pose", pose)
	Game.set_object_state(actor_id, "talk", _talk_enabled)


func _restore_state() -> void:
	if not persistent or actor_id == "":
		return
	var saved_pos: Variant = Game.get_object_state(actor_id, "position")
	if saved_pos != null:
		global_position = JsonUtil.array_to_vec2(saved_pos, global_position)
	facing = JsonUtil.array_to_vec2(Game.get_object_state(actor_id, "facing"), facing)
	pose = str(Game.get_object_state(actor_id, "pose", pose))
	_talk_enabled = bool(Game.get_object_state(actor_id, "talk", true))

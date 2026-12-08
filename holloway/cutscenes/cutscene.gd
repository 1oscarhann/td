class_name Cutscene
extends Node2D
## A scripted scene, driven by an AnimationPlayer timeline.
##
## HOW TO MAKE ONE
##   Root: Node2D with this script. Children:
##     AnimationPlayer   with an animation called "main" (the timeline)
##     Markers/...       Marker2D positions the timeline refers to by name
##     anything else     cutscene-only characters/props (a truck, an NPC):
##                       freed when the cutscene ends
##   Play it with World.play_cutscene(path) (ChapterScript.play_cutscene).
##
## WHAT THE TIMELINE CAN DO
##   Property tracks on this node (keyframe them like any property):
##     shake, greyscale, vignette, darken, letterbox, world_volume_db
##   Property tracks on child nodes (Truck:position, Holloway:visible, ...)
##   Method tracks on this node calling the helpers below: say(),
##     play_conversation(), hold_for_captions(), move_actor(), sfx(), ...
##
## Captions take as long as their text needs, which a fixed timeline can't
## know. So put hold_for_captions() after a conversation: the timeline pauses
## there until the captions are done. move_actor(..., wait = true) does the
## same for walks. Keep other keys >= 0.05s after a hold key (keys inside the
## same frame still fire).
##
## Actors are referenced by id: "player", an Npc's actor_id ("jamie"), the
## name of a child of this cutscene ("Holloway", "Truck"), or the id given to
## spawn_zombie(). Points are a Marker name under Markers/, an actor id, or a
## Vector2 relative to this cutscene.

signal finished(completed: bool)
## emit_event() from the timeline; chapter scripts can react mid-cutscene.
signal event(event_name: String)

const INPUT_LOCK := "cutscene"
const ZOMBIE_SCENE := preload("res://actors/zombie/zombie.tscn")

@export var animation_name: StringName = &"main"
## Move this cutscene's origin onto the player when it starts, so markers are
## relative to them. For scenes that can happen anywhere.
@export var anchor_to_player := false
## Black bars slide in at the start and out at the end.
@export var cinematic_bars := true
## Ease screen effects, World volume, shake and camera back to normal at the
## end. Turn off if the chapter script fades out first and resets itself.
@export var restore_on_finish := true
## Leave cinematic mode at the end (HUD back, bars out, zombies unfrozen).
## Turn off when the chapter script ends the scene itself (e.g. fades to
## black first): it must then call Game.set_cinematic(false) and ScreenFX.reset().
@export var hand_back_control := true

@export_group("Animatable")
## Sustained camera shake, 0..1 (on top of any kick()).
@export_range(0.0, 1.0) var shake := 0.0:
	set(v):
		shake = v
		if _running and _camera():
			_camera().set_sustained_trauma(v)
@export_range(0.0, 1.0) var greyscale := 0.0:
	set(v):
		greyscale = v
		if _running:
			ScreenFX.greyscale = v
@export_range(0.0, 1.0) var vignette := 0.0:
	set(v):
		vignette = v
		if _running:
			ScreenFX.vignette = v
@export_range(0.0, 1.0) var darken := 0.0:
	set(v):
		darken = v
		if _running:
			ScreenFX.darken = v
@export_range(0.0, 1.0) var letterbox := 0.0:
	set(v):
		letterbox = v
		if _running:
			ScreenFX.letterbox = v
## Volume of everything "in the world" (ambience, SFX, music). -40 = gone.
## Sounds played on the Cutscene bus (heartbeat, ringing) are not affected.
@export_range(-60.0, 6.0) var world_volume_db := 0.0:
	set(v):
		world_volume_db = v
		if _running:
			Audio.set_bus_db(&"World", v)

var _running := false
var _anim: AnimationPlayer
var _holds := 0
## Zombies spawned by spawn_zombie() that the timeline still controls.
var _puppets: Dictionary = {}  # id -> Zombie
var _ticker: Timer


func _ready() -> void:
	# A child timer to poll on: if this cutscene is freed mid-wait, the timer
	# goes with it and the waiting code simply never resumes (no errors).
	_ticker = Timer.new()
	_ticker.wait_time = 0.05
	add_child(_ticker)
	_ticker.start()


## Runs the timeline. Returns true when it reaches the end.
func play() -> bool:
	_anim = get_node_or_null("AnimationPlayer") as AnimationPlayer
	if _anim == null or not _anim.has_animation(animation_name):
		push_error("%s: needs an AnimationPlayer with an animation called '%s'" % [name, animation_name])
		queue_free()
		return false
	if anchor_to_player and _player():
		global_position = _player().global_position
	_running = true
	Game.lock_input(INPUT_LOCK)
	Game.set_cinematic(true)  # hides the HUD, freezes zombies
	if _player():
		_player().stop_walking()
	if cinematic_bars:
		ScreenFX.tween_to("letterbox", 1.0, 0.6)
	_anim.play(animation_name)
	await _anim.animation_finished
	_finish()
	return true


func is_playing() -> bool:
	return _running


func _finish() -> void:
	_running = false
	for id in _puppets:
		var zombie: Zombie = _puppets[id]
		if is_instance_valid(zombie):
			zombie.queue_free()  # never released: it was only a prop
	_puppets.clear()
	if cinematic_bars and hand_back_control:
		ScreenFX.tween_to("letterbox", 0.0, 0.6)
	if restore_on_finish:
		ScreenFX.tween_to("greyscale", 0.0, 1.0)
		ScreenFX.tween_to("vignette", 0.0, 1.0)
		ScreenFX.tween_to("darken", 0.0, 1.0)
		Audio.fade_bus(&"World", 0.0, 1.0)
		if _camera():
			_camera().set_sustained_trauma(0.0)
			_camera().clear_focus(0.8)
	if hand_back_control:
		Game.set_cinematic(false)
	Game.unlock_input(INPUT_LOCK)
	finished.emit(true)
	queue_free()


# --- Timeline flow ------------------------------------------------------------

## Pauses the timeline until every queued caption has been shown.
func hold_for_captions() -> void:
	if not CaptionManager.is_busy():
		return
	_add_hold()
	while CaptionManager.is_busy():
		await _ticker.timeout
	_release_hold()


## Pauses the timeline for a number of seconds (for waits a chapter script
## decides at runtime; on the timeline itself just leave a gap).
func hold_for(seconds: float) -> void:
	_add_hold()
	var left := seconds
	while left > 0.0:
		await _ticker.timeout
		left -= _ticker.wait_time
	_release_hold()


func emit_event(event_name: String) -> void:
	event.emit(event_name)


func _add_hold() -> void:
	_holds += 1
	_anim.speed_scale = 0.0


func _release_hold() -> void:
	_holds = maxi(_holds - 1, 0)
	if _holds == 0 and is_instance_valid(_anim):
		_anim.speed_scale = 1.0


# --- Captions -----------------------------------------------------------------

func say(speaker_id: String, text: String, duration := -1.0) -> void:
	CaptionManager.say(speaker_id, text, duration)


## Queues a conversation from data/dialogue (e.g. "chapter_01/holloway_arrives").
func play_conversation(dialogue_id: String) -> void:
	CaptionManager.play(dialogue_id)


func flash_caption(speaker_id: String, text: String, duration := 0.7) -> void:
	CaptionManager.flash(speaker_id, text, duration)


## Flashes the first line of a conversation, e.g. "shared/jamie_last_line".
func flash_conversation(dialogue_id: String, duration := 0.7) -> void:
	CaptionManager.flash_conversation(dialogue_id, duration)


# --- Sound --------------------------------------------------------------------
# Buses: "SFX"/"Ambience"/"Music" are part of the World (world_volume_db
# turns them down). "Cutscene" ignores it (heartbeats, ringing). "Echo" is a
# big reverb (memories).

func sfx(sound: String, volume_db := 0.0, bus := "SFX", pitch := 1.0) -> void:
	Audio.play(sound, volume_db, StringName(bus), pitch)


func sfx_at(sound: String, target: Variant, volume_db := 0.0) -> void:
	Audio.play_at(sound, point_of(target), volume_db)


func start_loop(loop_name: String, sound: String, volume_db := 0.0, bus := "SFX") -> void:
	Audio.start_loop(loop_name, sound, volume_db, StringName(bus))


func fade_loop(loop_name: String, volume_db: float, duration: float) -> void:
	Audio.fade_loop(loop_name, volume_db, duration)


func stop_loop(loop_name: String, fade_time := 0.0) -> void:
	Audio.stop_loop(loop_name, fade_time)


func fade_bus(bus: String, volume_db: float, duration: float) -> void:
	Audio.fade_bus(StringName(bus), volume_db, duration)


# --- Screen -------------------------------------------------------------------

## One-off camera jolt (0..1). For a sustained shake keyframe `shake`.
func kick(amount := 0.5) -> void:
	if _camera():
		_camera().add_trauma(amount)


func flash_white(fade_time := 0.4) -> void:
	ScreenFX.flash(Color.WHITE, fade_time)


func camera_focus(target: Variant, duration := 1.0) -> void:
	if _camera():
		_camera().focus_on(point_of(target), duration)


func camera_reset(duration := 1.0) -> void:
	if _camera():
		_camera().clear_focus(duration)


# --- Actors -------------------------------------------------------------------

func move_actor(actor_id: String, target: Variant, speed := 60.0, wait := false) -> void:
	await move_actor_path(actor_id, [target], speed, wait)


## Walks an actor through several points. Players and Npcs really walk
## (animated, facing the way they go); anything else (a truck, a zombie
## puppet) is slid along with a tween.
func move_actor_path(actor_id: String, targets: Array, speed := 60.0, wait := false) -> void:
	var actor := get_actor(actor_id)
	if actor == null or targets.is_empty():
		return
	var points := PackedVector2Array()
	for t in targets:
		points.append(point_of(t))
	if actor.has_method("walk_path"):
		actor.walk_path(points, speed)
		if wait:
			_add_hold()
			while is_instance_valid(actor) and actor.is_walking():
				await _ticker.timeout
			_release_hold()
		return
	var tween := create_tween()
	var from := actor.global_position
	for p in points:
		tween.tween_property(actor, "global_position", p, from.distance_to(p) / maxf(speed, 1.0))
		from = p
	if "facing" in actor:
		actor.facing = actor.global_position.direction_to(points[0])
	if wait:
		_add_hold()
		while tween.is_valid() and tween.is_running():
			await _ticker.timeout
		_release_hold()


## Teleports an actor (the player's camera snaps along; chunks load first).
func place_actor(actor_id: String, target: Variant) -> void:
	var actor := get_actor(actor_id)
	if actor == null:
		return
	var point := point_of(target)
	if actor is Player:
		var world := get_tree().get_first_node_in_group("world")
		world.teleport_player(point)
	elif actor.has_method("place_at"):
		actor.place_at(point)
	else:
		actor.global_position = point


## Turns an actor toward a point / marker / other actor.
func face_actor(actor_id: String, target: Variant) -> void:
	var actor := get_actor(actor_id)
	if actor == null:
		return
	var dir := actor.global_position.direction_to(point_of(target))
	if actor.has_method("face_direction"):
		actor.face_direction(dir)
	elif "facing" in actor:
		actor.facing = dir


## Calls any method on an actor: actor_call("jamie", "set_pose", ["down"]).
func actor_call(actor_id: String, method: String, args := []) -> void:
	var actor := get_actor(actor_id)
	if actor and actor.has_method(method):
		actor.callv(method, args)
	elif actor:
		push_warning("Cutscene: %s has no method %s" % [actor_id, method])


## Spawns a frozen zombie puppet at a point. move_actor() it around, then
## release_zombie() it to let it loose. Unreleased puppets vanish at the end.
func spawn_zombie(zombie_id: String, target: Variant) -> void:
	var zombie: Zombie = ZOMBIE_SCENE.instantiate()
	zombie.name = zombie_id
	zombie.position = point_of(target)  # Actors sits at the origin: local == global
	get_parent().add_child(zombie)
	zombie.set_frozen(true)
	_puppets[zombie_id] = zombie


## Lets a spawned zombie go. It turns on the player.
func release_zombie(zombie_id: String) -> void:
	var zombie: Zombie = _puppets.get(zombie_id)
	_puppets.erase(zombie_id)
	if is_instance_valid(zombie):
		zombie.hunt_player()


func get_actor(actor_id: String) -> Node2D:
	var actor := _find_actor(actor_id)
	if actor == null:
		push_warning("Cutscene %s: no actor '%s'" % [name, actor_id])
	return actor


## World position of a target: Marker name, actor id, or local Vector2.
func point_of(target: Variant) -> Vector2:
	if target is Vector2:
		return to_global(target)
	var key := str(target)
	var marker := get_node_or_null(NodePath("Markers/" + key)) as Node2D
	if marker:
		return marker.global_position
	var actor := _find_actor(key)
	if actor:
		return actor.global_position
	push_warning("Cutscene %s: no marker or actor '%s'" % [name, key])
	return global_position


func _find_actor(actor_id: String) -> Node2D:
	if actor_id == "player":
		return _player()
	if _puppets.has(actor_id) and is_instance_valid(_puppets[actor_id]):
		return _puppets[actor_id]
	var own := get_node_or_null(NodePath(actor_id)) as Node2D
	if own:
		return own
	for node in get_tree().get_nodes_in_group("actors"):
		if node.get("actor_id") == actor_id:
			return node
	return null


func _player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player


func _camera() -> CameraRig:
	var player := _player()
	return player.camera if player else null

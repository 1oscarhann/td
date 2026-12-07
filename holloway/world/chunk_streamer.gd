class_name ChunkStreamer
extends Node2D
## Streams chunk scenes in and out around a target (the player), so one big
## map can exist without loading screens.
## Chunk scenes live at CHUNK_DIR/chunk_<x>_<y>.tscn. A missing file just
## means "nothing there". Loading happens on a background thread.
##
## Zombies spawned by chunks go into `actors` (not the chunk), so a chase can
## cross chunk borders. When a chunk unloads, any streamed actor standing in
## it is removed too; it respawns from its marker next time unless it died.

signal chunk_loaded(coords: Vector2i, chunk: Chunk)
signal chunk_unloaded(coords: Vector2i)

const CHUNK_DIR := "res://world/chunks/"

@export var chunk_size := Vector2i(512, 512)
## Chunks within this many chunks of the target are loaded...
@export var load_radius := 1
## ...and only unloaded beyond this many. The gap stops thrashing at borders.
@export var unload_radius := 2
@export var target: Node2D
@export var actors: Node2D

var _loaded: Dictionary = {}   # Vector2i -> Chunk
var _pending: Dictionary = {}  # Vector2i -> String path (threaded load in flight)
var _center := Vector2i(2147483647, 2147483647)


func _process(_delta: float) -> void:
	_poll_pending()
	if target == null:
		return
	var c := world_to_chunk(target.global_position)
	if c != _center:
		_center = c
		_update_around(c, false)


func world_to_chunk(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / chunk_size.x), floori(pos.y / chunk_size.y))


## Loads everything around pos right now (blocking). Use after teleports and
## on world start, so the player never stands in an empty void.
func load_around_now(pos: Vector2) -> void:
	_center = world_to_chunk(pos)
	_update_around(_center, true)


func loaded_chunks() -> Array:
	return _loaded.keys()


func _update_around(center: Vector2i, blocking: bool) -> void:
	for y in range(center.y - load_radius, center.y + load_radius + 1):
		for x in range(center.x - load_radius, center.x + load_radius + 1):
			var c := Vector2i(x, y)
			if _loaded.has(c):
				continue
			if _pending.has(c):
				if blocking:
					_finish_pending(c)
				continue
			_request(c, blocking)
	for c in _loaded.keys():
		if absi(c.x - center.x) > unload_radius or absi(c.y - center.y) > unload_radius:
			_unload(c)


func _request(c: Vector2i, blocking: bool) -> void:
	var path := _path_for(c)
	if not ResourceLoader.exists(path):
		return
	if blocking:
		_instantiate(c, load(path))
	elif ResourceLoader.load_threaded_request(path) == OK:
		_pending[c] = path


func _poll_pending() -> void:
	for c in _pending.keys():
		var status := ResourceLoader.load_threaded_get_status(_pending[c])
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			_finish_pending(c)
		elif status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			push_error("Failed to load chunk %s" % _pending[c])
			_pending.erase(c)


func _finish_pending(c: Vector2i) -> void:
	var path: String = _pending[c]
	_pending.erase(c)
	var scene := ResourceLoader.load_threaded_get(path) as PackedScene  # blocks if not done yet
	# The player may have moved on while it was loading.
	if scene and _in_range(c, unload_radius):
		_instantiate(c, scene)


func _instantiate(c: Vector2i, scene: PackedScene) -> void:
	var chunk := scene.instantiate() as Chunk
	if chunk == null:
		push_error("Chunk scene %s must have chunk.gd on its root" % _path_for(c))
		return
	chunk.chunk_id = "chunk_%d_%d" % [c.x, c.y]  # prefix of its zombies' save ids
	chunk.name = chunk.chunk_id
	chunk.position = Vector2(c.x * chunk_size.x, c.y * chunk_size.y)
	add_child(chunk)
	_loaded[c] = chunk
	if actors:
		chunk.spawn_actors(actors)
	chunk_loaded.emit(c, chunk)


func _unload(c: Vector2i) -> void:
	var chunk: Chunk = _loaded[c]
	_loaded.erase(c)
	for actor in get_tree().get_nodes_in_group("streamed_actors"):
		if actor is Node2D and world_to_chunk(actor.global_position) == c:
			actor.queue_free()
	chunk.queue_free()
	chunk_unloaded.emit(c)


func _in_range(c: Vector2i, radius: int) -> bool:
	return absi(c.x - _center.x) <= radius and absi(c.y - _center.y) <= radius


func _path_for(c: Vector2i) -> String:
	return "%schunk_%d_%d.tscn" % [CHUNK_DIR, c.x, c.y]

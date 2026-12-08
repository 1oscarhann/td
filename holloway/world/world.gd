extends Node2D
## Root of the playable world. Wires the player, chunk streaming and the
## chapter flow together. One World for the whole game: chapters change what
## happens in it, not which scene is loaded.

@onready var player: Player = $Actors/Player
@onready var streamer: ChunkStreamer = $Chunks
@onready var spawns: Node2D = $Spawns
@onready var actors: Node2D = $Actors

var _cutscene: Cutscene


func _ready() -> void:
	add_to_group("world")
	Audio.set_ambience("ambience_night", -12.0)
	ChapterManager.attach_world(self)
	ChapterManager.spawn_requested.connect(_on_spawn_requested)
	if Game.loading_from_save:
		Game.loading_from_save = false
		player.load_save_data(SaveManager.take_pending_player_data())
		teleport_player(player.global_position)
		ChapterManager.resume_chapter()
	else:
		ChapterManager.start_chapter(ChapterManager.current_index)


## Moves the player and makes sure the map around them is loaded first.
func teleport_player(pos: Vector2) -> void:
	player.global_position = pos
	player.velocity = Vector2.ZERO
	streamer.load_around_now(pos)
	player.camera.reset_smoothing()


## Plays a cutscene scene (res://cutscenes/...). Returns true when it ran to
## the end. It lives under Actors so its characters y-sort with everyone else.
func play_cutscene(path: String) -> bool:
	var scene := load(path) as PackedScene
	if scene == null:
		push_error("Cutscene not found: %s" % path)
		return false
	_cutscene = scene.instantiate() as Cutscene
	if _cutscene == null:
		push_error("%s has no Cutscene script on its root" % path)
		return false
	actors.add_child(_cutscene)
	return await _cutscene.play()


func is_cutscene_playing() -> bool:
	return is_instance_valid(_cutscene) and _cutscene.is_playing()


func _on_spawn_requested(spawn_name: String) -> void:
	var marker := spawns.get_node_or_null(spawn_name) as Node2D
	if marker == null:
		push_warning("No spawn marker called '%s' under World/Spawns" % spawn_name)
		return
	teleport_player(marker.global_position)

extends Node2D
## Root of the playable world. Wires the player, chunk streaming and the
## chapter flow together. One World for the whole game: chapters change what
## happens in it, not which scene is loaded.

@onready var player: Player = $Actors/Player
@onready var streamer: ChunkStreamer = $Chunks
@onready var spawns: Node2D = $Spawns


func _ready() -> void:
	add_to_group("world")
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


func _on_spawn_requested(spawn_name: String) -> void:
	var marker := spawns.get_node_or_null(spawn_name) as Node2D
	if marker == null:
		push_warning("No spawn marker called '%s' under World/Spawns" % spawn_name)
		return
	teleport_player(marker.global_position)

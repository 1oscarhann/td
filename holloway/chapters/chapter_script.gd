class_name ChapterScript
extends Node
## Base class for per-chapter story logic. ChapterManager creates one under
## the World when a chapter starts (or a save is loaded) and calls begin().
## Scripts must be resumable: check flags to skip beats that already happened.


func begin() -> void:
	pass


func flag(flag_name: String) -> bool:
	return ChapterManager.has_flag(flag_name)


func set_flag(flag_name: String, value: Variant = true) -> void:
	ChapterManager.set_flag(flag_name, value)


## Waits using a Timer that is our child: if this script is freed mid-wait
## (scene change, load), the wait just never finishes instead of resuming
## on a dead object.
func wait(seconds: float) -> void:
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = seconds
	add_child(timer)
	timer.start()
	await timer.timeout
	timer.queue_free()


## The World this script lives under.
func world() -> Node:
	return get_parent()


func player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player


## Plays res://cutscenes/<...>.tscn and waits. False if it didn't finish.
func play_cutscene(path: String) -> bool:
	return await world().play_cutscene(path)


## Mid-chapter autosave. Dying reloads the newest save, so call this right
## before a beat that can kill the player, while the flags/objective still
## describe "about to start this beat" (so begin() can replay it).
func checkpoint() -> void:
	SaveManager.save_game(SaveManager.AUTOSAVE)


## Finds an NPC by actor_id (see Npc), or null if it isn't loaded.
func find_actor(actor_id: String) -> Node2D:
	for node in get_tree().get_nodes_in_group("actors"):
		if node.get("actor_id") == actor_id:
			return node
	return null

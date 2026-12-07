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

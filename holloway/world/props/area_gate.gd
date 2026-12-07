class_name AreaGate
extends StaticBody2D
## Blocks the way into an area until ChapterManager unlocks it
## (chapters.json "unlocks", or ChapterManager.unlock_area(id) from a script).
## Placeholder look: a plank barricade. Note: zombie navigation ignores it.

@export var area_id := ""


func _ready() -> void:
	ChapterManager.areas_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var open := ChapterManager.is_area_unlocked(area_id)
	visible = not open
	for child in get_children():
		if child is CollisionShape2D:
			child.set_deferred("disabled", open)

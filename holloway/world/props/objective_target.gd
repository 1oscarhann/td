class_name ObjectiveTarget
extends Marker2D
## Marks where an objective points. The HUD marker shows the target whose
## objective_id matches ChapterManager's current objective.
## Keep these in world.tscn (not inside chunks) so they exist even when the
## area they point at isn't streamed in.

@export var objective_id := ""


func _ready() -> void:
	add_to_group("objective_targets")

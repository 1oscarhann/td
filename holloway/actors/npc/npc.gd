class_name Npc
extends StaticBody2D
## A simple non-hostile character (placeholder: Jamie in Ch1).
## Talking cycles through `talk_dialogues`. Story-critical dialogue is driven
## by chapter scripts instead, so this only handles idle chatter.

## Dialogue ids played in turn when the player talks to this NPC.
@export var talk_dialogues: PackedStringArray = []
## 1-based chapter numbers this NPC exists in. Empty = every chapter.
@export var only_in_chapters: PackedInt32Array = []

var _next_line := 0

@onready var _talk: Interactable = $Talk


func _ready() -> void:
	add_to_group("npcs")
	if not only_in_chapters.is_empty():
		var number := int(ChapterManager.current_chapter().get("number", 0))
		if not number in only_in_chapters:
			queue_free()
			return
	_talk.interacted.connect(_on_talk)


func _on_talk(_by: Node) -> void:
	if talk_dialogues.is_empty() or CaptionManager.is_busy():
		return
	CaptionManager.play(talk_dialogues[_next_line % talk_dialogues.size()])
	_next_line += 1

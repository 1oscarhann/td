class_name Interactable
extends Area2D
## Something the player can use with the interact key (E).
## Put it on the "interact" physics layer (4); the player's InteractArea finds it.
## Either connect to `interacted` or extend this and override _on_interact().

signal interacted(by: Node)

@export var prompt := "Interact"
@export var enabled := true


func _ready() -> void:
	monitoring = false  # we only need to be found, not to find things ourselves


func interact(by: Node) -> void:
	if not enabled:
		return
	interacted.emit(by)
	_on_interact(by)


func _on_interact(_by: Node) -> void:
	pass

class_name State
extends Node
## Base class for StateMachine states. Override what you need.

var machine: StateMachine


## Called on entering. msg carries optional data from whoever triggered the transition.
func enter(_msg: Dictionary) -> void:
	pass


func exit() -> void:
	pass


func physics_update(_delta: float) -> void:
	pass

class_name StateMachine
extends Node
## Minimal node-based finite state machine. Every child that extends State is
## a state, addressed by its node name: transition_to(&"Chase").
## The machine drives the current state's physics_update each physics frame.

signal state_changed(from_state: StringName, to_state: StringName)

## Leave empty to start in the first child state.
@export var initial_state: State

var current: State
var states: Dictionary = {}  # StringName -> State


func _ready() -> void:
	for child in get_children():
		if child is State:
			states[child.name] = child
			child.machine = self
	# Wait for the owner (e.g. the Zombie) so states can use its @onready vars,
	# and so the owner can still swap initial_state in its own _ready().
	if owner and not owner.is_node_ready():
		await owner.ready
	var start: State = initial_state
	if start == null and not states.is_empty():
		start = states.values()[0]
	if start:
		current = start
		current.enter({})


func _physics_process(delta: float) -> void:
	if current:
		current.physics_update(delta)


func transition_to(state_name: StringName, msg: Dictionary = {}) -> void:
	if not states.has(state_name):
		push_error("%s: no state called '%s'" % [owner.name if owner else name, state_name])
		return
	var previous := current
	if previous:
		previous.exit()
	current = states[state_name]
	current.enter(msg)
	state_changed.emit(previous.name if previous else &"", state_name)


func current_name() -> StringName:
	return current.name if current else &""

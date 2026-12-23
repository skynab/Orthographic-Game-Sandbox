class_name StateMachine
extends Node
## Runs exactly one child State at a time.
##
## The machine doesn't tick itself: its owner calls physics_update() / update()
## from its own process functions, so the order relative to movement
## (move_and_slide etc.) is explicit.

signal state_changed(previous: StringName, current: StringName)

@export var initial_state: State

var current: State
var _states: Dictionary = {}


func _ready() -> void:
	for child in get_children():
		if child is State:
			_states[child.name] = child
			child.machine = self
	current = initial_state if initial_state else get_child(0) as State
	# Enter once the owner is ready, so states can use any of its nodes.
	var host: Node = owner if owner else get_parent()
	host.ready.connect(func() -> void: current.enter({}), CONNECT_ONE_SHOT)


func physics_update(delta: float) -> void:
	if current:
		current.physics_update(delta)


func update(delta: float) -> void:
	if current:
		current.update(delta)


func transition_to(state_name: StringName, msg: Dictionary = {}) -> void:
	var next: State = _states.get(state_name)
	if next == null:
		push_error("StateMachine: no state named '%s'." % state_name)
		return
	var previous: StringName = current.name if current else &""
	if current:
		current.exit()
	current = next
	current.enter(msg)
	state_changed.emit(previous, state_name)


func current_name() -> StringName:
	return current.name if current else &""

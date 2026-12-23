class_name State
extends Node
## One behaviour of a StateMachine. Override what you need; call
## machine.transition_to(&"OtherState") to switch.

var machine: StateMachine


func enter(_msg: Dictionary) -> void:
	pass


func exit() -> void:
	pass


func update(_delta: float) -> void:
	pass


func physics_update(_delta: float) -> void:
	pass

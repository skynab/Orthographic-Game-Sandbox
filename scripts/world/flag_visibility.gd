class_name FlagVisibility
extends Node3D
## Shown only while a flag is set (or only while it isn't, with `invert`): the
## lighthouse's lamp once it's relit, say. Lights under it go dark with it.
## With `disable_when_hidden`, what's under it also stops while hidden: props'
## collision and Interactables leave the physics world (a camp that isn't
## there yet can't be bumped into or searched).

@export var flag := &""
@export var invert := false
@export var disable_when_hidden := false


func _ready() -> void:
	EventBus.flag_changed.connect(func(_flag: StringName, _value: Variant) -> void: _refresh())
	_refresh()


func _refresh() -> void:
	visible = GameState.is_flag_set(flag) != invert
	if disable_when_hidden:
		process_mode = Node.PROCESS_MODE_INHERIT if visible else Node.PROCESS_MODE_DISABLED

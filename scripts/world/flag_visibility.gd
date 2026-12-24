class_name FlagVisibility
extends Node3D
## Shown only while a flag is set (or only while it isn't, with `invert`): the
## lighthouse's lamp once it's relit, say. Lights under it go dark with it.

@export var flag := &""
@export var invert := false


func _ready() -> void:
	EventBus.flag_changed.connect(func(_flag: StringName, _value: Variant) -> void: _refresh())
	_refresh()


func _refresh() -> void:
	visible = GameState.is_flag_set(flag) != invert

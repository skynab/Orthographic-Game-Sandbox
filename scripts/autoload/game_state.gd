extends Node
## Everything that must survive a scene change or a save/load lives here.
## Phase 0 only tracks story flags; inventory, crew and the Crawler come in Phase 5.

var flags: Dictionary = {}


func set_flag(flag: StringName, value: Variant = true) -> void:
	if flags.has(flag) and typeof(flags[flag]) == typeof(value) and flags[flag] == value:
		return
	flags[flag] = value
	EventBus.flag_changed.emit(flag, value)


func get_flag(flag: StringName, default: Variant = false) -> Variant:
	return flags.get(flag, default)


func has_flag(flag: StringName) -> bool:
	return flags.has(flag)


func reset() -> void:
	flags.clear()


func to_dict() -> Dictionary:
	return {"flags": flags.duplicate(true)}


func from_dict(data: Dictionary) -> void:
	reset()
	var saved_flags: Dictionary = data.get("flags", {})
	for key in saved_flags:
		flags[StringName(key)] = saved_flags[key]

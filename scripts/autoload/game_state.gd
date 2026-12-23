extends Node
## Everything that must survive a scene change or a save/load lives here:
## story flags, scrap (money), items and how each character feels about you.
## Crew roster and the Crawler come in Phase 5.

var flags: Dictionary = {}
var scrap := 0
## item id -> count
var items: Dictionary = {}
## character id -> int
var affinity: Dictionary = {}


func set_flag(flag: StringName, value: Variant = true) -> void:
	if flags.has(flag) and typeof(flags[flag]) == typeof(value) and flags[flag] == value:
		return
	flags[flag] = value
	EventBus.flag_changed.emit(flag, value)


func get_flag(flag: StringName, default: Variant = false) -> Variant:
	return flags.get(flag, default)


func has_flag(flag: StringName) -> bool:
	return flags.has(flag)


## True if the flag exists and holds a "truthy" value (true, non-zero, non-empty).
func is_flag_set(flag: StringName) -> bool:
	var value: Variant = flags.get(flag)
	match typeof(value):
		TYPE_BOOL:
			return value
		TYPE_INT, TYPE_FLOAT:
			return value != 0
		TYPE_STRING, TYPE_STRING_NAME:
			return not String(value).is_empty()
	return false


func give_scrap(amount: int) -> void:
	scrap += amount


## Returns false (and takes nothing) if there isn't enough.
func take_scrap(amount: int) -> bool:
	if scrap < amount:
		return false
	scrap -= amount
	return true


func item_count(item: StringName) -> int:
	return items.get(item, 0)


func give_item(item: StringName, count: int = 1) -> void:
	items[item] = item_count(item) + count


func take_item(item: StringName, count: int = 1) -> bool:
	if item_count(item) < count:
		return false
	items[item] = item_count(item) - count
	if items[item] == 0:
		items.erase(item)
	return true


func get_affinity(character: StringName) -> int:
	return affinity.get(character, 0)


func add_affinity(character: StringName, amount: int) -> void:
	affinity[character] = get_affinity(character) + amount


func reset() -> void:
	flags.clear()
	items.clear()
	affinity.clear()
	scrap = 0


func to_dict() -> Dictionary:
	return {
		"flags": flags.duplicate(true),
		"scrap": scrap,
		"items": items.duplicate(true),
		"affinity": affinity.duplicate(true),
	}


func from_dict(data: Dictionary) -> void:
	reset()
	var saved_flags: Dictionary = data.get("flags", {})
	for key in saved_flags:
		flags[StringName(key)] = saved_flags[key]
	scrap = int(data.get("scrap", 0))
	var saved_items: Dictionary = data.get("items", {})
	for key in saved_items:
		items[StringName(key)] = int(saved_items[key])
	var saved_affinity: Dictionary = data.get("affinity", {})
	for key in saved_affinity:
		affinity[StringName(key)] = int(saved_affinity[key])

class_name DialogueContext
extends RefCounted
## Everything a dialogue condition (`[if ...]`, `if`) or `do` line can use.
## Values: `scrap`. Functions: the methods below, e.g.
##   [if has_flag("met_ilse") and scrap >= 20]
##   do give_item("valve", 2)

const INPUT_NAMES: PackedStringArray = ["scrap"]


func input_values() -> Array:
	return [GameState.scrap]


func has_flag(flag_name: String) -> bool:
	return GameState.is_flag_set(StringName(flag_name))


func flag(flag_name: String) -> Variant:
	return GameState.get_flag(StringName(flag_name), false)


func set_flag(flag_name: String, value: Variant = true) -> void:
	GameState.set_flag(StringName(flag_name), value)


func clear_flag(flag_name: String) -> void:
	GameState.set_flag(StringName(flag_name), false)


func has_item(item: String, count: int = 1) -> bool:
	return GameState.item_count(StringName(item)) >= count


func item_count(item: String) -> int:
	return GameState.item_count(StringName(item))


func give_item(item: String, count: int = 1) -> void:
	GameState.give_item(StringName(item), count)


func take_item(item: String, count: int = 1) -> bool:
	return GameState.take_item(StringName(item), count)


func give_scrap(amount: int) -> void:
	GameState.give_scrap(amount)


func take_scrap(amount: int) -> bool:
	return GameState.take_scrap(amount)


func fuel_percent() -> int:
	return roundi(100.0 * GameState.crawler_fuel / GameState.crawler_max_fuel)


func hull_percent() -> int:
	return roundi(100.0 * GameState.crawler_hull / GameState.crawler_max_hull)


func give_fuel(amount: float) -> void:
	GameState.refuel_crawler(amount)


## Fill the Crawler's tank to the top.
func refuel() -> void:
	GameState.refuel_crawler()


## Patch the Crawler's hull back to full.
func repair() -> void:
	GameState.repair_crawler()


func affinity(character: String) -> int:
	return GameState.get_affinity(StringName(character))


func add_affinity(character: String, amount: int) -> void:
	GameState.add_affinity(StringName(character), amount)

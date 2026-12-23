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
	EventBus.toast.emit("+%d fuel" % roundi(amount))


## Fill the Crawler's tank to the top (free).
func refuel() -> void:
	GameState.refuel_crawler()


## Patch the Crawler's hull back to full (free).
func repair() -> void:
	GameState.repair_crawler()


## Juno's prices: 1 scrap per 10 fuel, 1 per 7 hull (at least 1).
func refuel_cost() -> int:
	return maxi(1, ceili((GameState.crawler_max_fuel - GameState.crawler_fuel) / 10.0))


func repair_cost() -> int:
	return maxi(1, ceili((GameState.crawler_max_hull - GameState.crawler_hull) / 7.0))


## Pay for a full tank. False (and nothing happens) if you can't afford it.
func pay_for_refuel() -> bool:
	if not GameState.take_scrap(refuel_cost()):
		return false
	GameState.refuel_crawler()
	return true


func pay_for_repair() -> bool:
	if not GameState.take_scrap(repair_cost()):
		return false
	GameState.repair_crawler()
	return true


func upgrade_level(upgrade: String) -> int:
	return GameState.upgrade_level(StringName(upgrade))


func upgrade_cost(upgrade: String) -> int:
	return GameState.upgrade_cost(StringName(upgrade))


func upgrade_maxed(upgrade: String) -> bool:
	return GameState.upgrade_cost(StringName(upgrade)) < 0


## e.g. "Engine tune 1/2 (40 scrap)".
func upgrade_label(upgrade: String) -> String:
	var data := Database.upgrade(StringName(upgrade))
	if data == null:
		return upgrade
	var level := GameState.upgrade_level(data.id)
	if level >= data.max_level():
		return "%s (fitted)" % data.display_name
	return "%s %d/%d (%d scrap)" % [data.display_name, level + 1, data.max_level(), data.costs[level]]


func buy_upgrade(upgrade: String) -> bool:
	return GameState.buy_upgrade(StringName(upgrade))


func in_crew(character: String) -> bool:
	return GameState.in_crew(StringName(character))


func recruit(character: String) -> void:
	GameState.recruit(StringName(character))


func dismiss(character: String) -> void:
	GameState.dismiss(StringName(character))


func is_quest_done(quest: String) -> bool:
	return GameState.is_quest_done(StringName(quest))


func quest_stage(quest: String) -> int:
	return GameState.quest_stage(StringName(quest))


func start_quest(quest: String) -> void:
	GameState.start_quest(StringName(quest))


func set_quest_stage(quest: String, stage: int) -> void:
	GameState.set_quest_stage(StringName(quest), stage)


func complete_quest(quest: String) -> void:
	GameState.complete_quest(StringName(quest))


func affinity(character: String) -> int:
	return GameState.get_affinity(StringName(character))


func add_affinity(character: String, amount: int) -> void:
	GameState.add_affinity(StringName(character), amount)

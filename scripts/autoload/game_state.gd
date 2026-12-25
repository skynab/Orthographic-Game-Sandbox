extends Node
## Everything that must survive a scene change or a save/load lives here:
## story flags, scrap (money), items, quests, the crew, how each character
## feels about you, the Crawler (fuel, hull, upgrades) and the player's
## health, ammo and med-kits. Changes the player should notice announce
## themselves with EventBus.toast.

## quests[id] holds this once a quest is finished.
const QUEST_DONE := 1000
const CRAWLER_BASE_FUEL := 100.0
const CRAWLER_BASE_HULL := 100.0

var flags: Dictionary = {}
var scrap := 0
## item id -> count
var items: Dictionary = {}
## character id -> int
var affinity: Dictionary = {}
## quest id -> stage index (or QUEST_DONE)
var quests: Dictionary = {}
## Character ids riding along in the Crawler.
var crew: Array[StringName] = []
## upgrade id -> level bought
var upgrades: Dictionary = {}

## Freight on the Crawler's deck (Freight): goods, to, pay, fragile, condition, from.
var cargo: Array[Dictionary] = []
## Hub id (String) -> its board's open contracts.
var freight_offers: Dictionary = {}
## The road clock (DayCycle): hours since midnight, and which day it is.
var clock_hours := 8.0
var day := 1
var crawler_fuel := CRAWLER_BASE_FUEL
var crawler_hull := CRAWLER_BASE_HULL
var crawler_max_fuel: float:
	get:
		return CRAWLER_BASE_FUEL + upgrade_bonus(&"max_fuel")
var crawler_max_hull: float:
	get:
		return CRAWLER_BASE_HULL + upgrade_bonus(&"max_hull")

## The player's stats, carried between levels. Negative = "start full".
var player_health := -1
var player_medkits := -1
var player_ammo := -1.0

## Seconds played with a level loaded.
var play_time := 0.0


func _process(delta: float) -> void:
	if SceneLoader.current_level:
		play_time += delta


## A fresh game: empty state, plus the Depot's job and package.
func new_game() -> void:
	reset()
	start_quest(&"north_road")
	give_item(&"depot_package")


# --- Flags -------------------------------------------------------------------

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


# --- Scrap and items ---------------------------------------------------------------

func give_scrap(amount: int) -> void:
	scrap += amount
	EventBus.toast.emit("+%d scrap" % amount)


## Returns false (and takes nothing) if there isn't enough.
func take_scrap(amount: int) -> bool:
	if scrap < amount:
		return false
	scrap -= amount
	if amount > 0:
		EventBus.toast.emit("-%d scrap" % amount)
	return true


func item_count(item: StringName) -> int:
	return items.get(item, 0)


func give_item(item: StringName, count: int = 1) -> void:
	items[item] = item_count(item) + count
	var data := Database.item(item)
	EventBus.toast.emit("Got: %s" % (data.display_name if data else String(item)))


func take_item(item: StringName, count: int = 1) -> bool:
	if item_count(item) < count:
		return false
	items[item] = item_count(item) - count
	if items[item] == 0:
		items.erase(item)
	return true


# --- Characters --------------------------------------------------------------------

func get_affinity(character: StringName) -> int:
	return affinity.get(character, 0)


func add_affinity(character: StringName, amount: int) -> void:
	affinity[character] = get_affinity(character) + amount


# --- Endings ------------------------------------------------------------------------

const ENDINGS := {
	&"depot": "THE DEPOT'S COURIER",
	&"towns": "WATER FOR THE TOWNS",
	&"free_road": "THE FREE ROAD",
}


## Which ending you reached (&"" before the end).
func ending() -> StringName:
	for id: StringName in ENDINGS:
		if is_flag_set(StringName("ending_" + id)):
			return id
	return &""


func end_game(id: StringName) -> void:
	if ending() != &"":
		return
	set_flag(StringName("ending_" + id))
	complete_quest(&"spillway")
	EventBus.game_ended.emit(id)


# --- Perks (lasting rewards from side jobs; stored as "perk_<id>" flags) ----------------

const PERKS := {
	&"governor": "Tern's governor: the Crawler burns 20% less fuel",
	&"open_road": "The Cut is clear: no more ambushes on the road",
	&"charts": "Nell's charts: the Reach's shallows burn far less fuel",
	&"wreckers": "The Wreckers have scattered: no more ambushes in the Reach",
	&"spotlight": "The Wreckers' spotlight: the Crawler's headlights reach much farther",
}


func grant_perk(perk: StringName) -> void:
	if has_perk(perk):
		return
	set_flag(StringName("perk_" + perk))
	EventBus.toast.emit(PERKS.get(perk, String(perk)))


func has_perk(perk: StringName) -> bool:
	return is_flag_set(StringName("perk_" + perk))


func in_crew(character: StringName) -> bool:
	return crew.has(character)


func recruit(character: StringName) -> void:
	if in_crew(character):
		return
	crew.append(character)
	EventBus.toast.emit("%s joined the crew" % _character_name(character))
	EventBus.crew_changed.emit()


func dismiss(character: StringName) -> void:
	if crew.has(character):
		crew.erase(character)
		EventBus.crew_changed.emit()


# --- Quests ------------------------------------------------------------------------

func quest_stage(quest: StringName) -> int:
	return quests.get(quest, -1)


func is_quest_active(quest: StringName) -> bool:
	var stage := quest_stage(quest)
	return stage >= 0 and stage != QUEST_DONE


func is_quest_done(quest: StringName) -> bool:
	return quest_stage(quest) == QUEST_DONE


func start_quest(quest: StringName) -> void:
	if quests.has(quest):
		return
	quests[quest] = 0
	EventBus.toast.emit("New job: %s" % _quest_title(quest))
	EventBus.quest_changed.emit(quest, 0)


func set_quest_stage(quest: StringName, stage: int) -> void:
	if quest_stage(quest) == stage or is_quest_done(quest):
		return
	var started := quests.has(quest)
	quests[quest] = stage
	EventBus.toast.emit(("Job updated: %s" if started else "New job: %s") % _quest_title(quest))
	EventBus.quest_changed.emit(quest, stage)


func complete_quest(quest: StringName) -> void:
	if is_quest_done(quest):
		return
	quests[quest] = QUEST_DONE
	EventBus.toast.emit("Job done: %s" % _quest_title(quest))
	EventBus.quest_changed.emit(quest, QUEST_DONE)


# --- The Crawler -------------------------------------------------------------------

func refuel_crawler(amount: float = INF) -> void:
	crawler_fuel = minf(crawler_fuel + amount, crawler_max_fuel)


func repair_crawler(amount: float = INF) -> void:
	crawler_hull = minf(crawler_hull + amount, crawler_max_hull)


func upgrade_level(upgrade: StringName) -> int:
	return upgrades.get(upgrade, 0)


## Scrap cost of the next level, or -1 if it's maxed (or unknown).
func upgrade_cost(upgrade: StringName) -> int:
	var data := Database.upgrade(upgrade)
	var level := upgrade_level(upgrade)
	if data == null or level >= data.max_level():
		return -1
	return data.costs[level]


## What's stopping you fitting the next level (other than scrap): a list of
## short reasons such as "Engine tune 2", "a gearbox (salvage)", "Juno aboard".
## Empty when it can be fitted (or it's maxed).
func upgrade_missing(upgrade: StringName) -> PackedStringArray:
	var missing := PackedStringArray()
	var data := Database.upgrade(upgrade)
	if data == null or upgrade_level(upgrade) >= data.max_level():
		return missing
	for need: StringName in data.requires:
		if upgrade_level(need) < int(data.requires[need]):
			var other := Database.upgrade(need)
			missing.append("%s %d" % [other.display_name if other else String(need), int(data.requires[need])])
	if data.part != &"" and upgrade_level(upgrade) == 0 and item_count(data.part) <= 0:
		var item := Database.item(data.part)
		missing.append(item.display_name if item else String(data.part))
	if data.crew != &"" and not in_crew(data.crew):
		missing.append("%s in the crew" % _character_name(data.crew))
	return missing


## Pay for and fit the next level. False if it's maxed, locked or you can't
## afford it. The first level uses up its salvage part.
func buy_upgrade(upgrade: StringName) -> bool:
	var cost := upgrade_cost(upgrade)
	if cost < 0 or not upgrade_missing(upgrade).is_empty() or scrap < cost:
		return false
	var data := Database.upgrade(upgrade)
	take_scrap(cost)
	if data.part != &"" and upgrade_level(upgrade) == 0:
		take_item(data.part)
	upgrades[upgrade] = upgrade_level(upgrade) + 1
	if data.stats.has(&"max_fuel"):
		crawler_fuel += float(data.stats[&"max_fuel"])
	if data.stats.has(&"max_hull"):
		crawler_hull += float(data.stats[&"max_hull"])
	EventBus.toast.emit("Fitted: %s %d/%d" % [data.display_name, upgrade_level(upgrade), data.max_level()])
	return true


## Total bonus to `stat` from every upgrade bought.
func upgrade_bonus(stat: StringName) -> float:
	var total := 0.0
	for id in upgrades:
		var data := Database.upgrade(id)
		if data and data.stats.has(stat):
			total += float(data.stats[stat]) * upgrades[id]
	return total


## Scrap from caches and stashes, with the scrap magnet's bonus.
func give_found_scrap(amount: int) -> void:
	give_scrap(roundi(amount * (1.0 + upgrade_bonus(&"scrap_bonus"))))


# --- Saving ------------------------------------------------------------------------

func reset() -> void:
	flags.clear()
	items.clear()
	affinity.clear()
	quests.clear()
	crew.clear()
	upgrades.clear()
	cargo.clear()
	freight_offers.clear()
	clock_hours = 8.0
	day = 1
	scrap = 0
	crawler_fuel = CRAWLER_BASE_FUEL
	crawler_hull = CRAWLER_BASE_HULL
	player_health = -1
	player_medkits = -1
	player_ammo = -1.0
	play_time = 0.0


func to_dict() -> Dictionary:
	return {
		"flags": flags.duplicate(true),
		"scrap": scrap,
		"items": items.duplicate(true),
		"affinity": affinity.duplicate(true),
		"quests": quests.duplicate(true),
		"crew": Array(crew).map(func(id: StringName) -> String: return String(id)),
		"upgrades": upgrades.duplicate(true),
		"clock": {"hours": clock_hours, "day": day},
		"freight": {"cargo": cargo.duplicate(true), "offers": freight_offers.duplicate(true)},
		"crawler": {"fuel": crawler_fuel, "hull": crawler_hull},
		"player": {"health": player_health, "medkits": player_medkits, "ammo": player_ammo},
		"play_time": play_time,
	}


func from_dict(data: Dictionary) -> void:
	reset()
	var saved_flags: Dictionary = data.get("flags", {})
	for key in saved_flags:
		flags[StringName(key)] = saved_flags[key]
	scrap = int(data.get("scrap", 0))
	items = _int_dict(data.get("items", {}))
	affinity = _int_dict(data.get("affinity", {}))
	quests = _int_dict(data.get("quests", {}))
	upgrades = _int_dict(data.get("upgrades", {}))
	for id in data.get("crew", []):
		crew.append(StringName(id))
	var clock: Dictionary = data.get("clock", {})
	clock_hours = fposmod(float(clock.get("hours", 8.0)), 24.0)
	day = maxi(int(clock.get("day", 1)), 1)
	var freight: Dictionary = data.get("freight", {})
	for crate: Dictionary in freight.get("cargo", []):
		cargo.append(crate)
	freight_offers = (freight.get("offers", {}) as Dictionary).duplicate(true)
	var crawler: Dictionary = data.get("crawler", {})
	crawler_fuel = minf(float(crawler.get("fuel", crawler_max_fuel)), crawler_max_fuel)
	crawler_hull = minf(float(crawler.get("hull", crawler_max_hull)), crawler_max_hull)
	var player: Dictionary = data.get("player", {})
	player_health = int(player.get("health", -1))
	player_medkits = int(player.get("medkits", -1))
	player_ammo = float(player.get("ammo", -1.0))
	play_time = float(data.get("play_time", 0.0))


## JSON numbers come back as floats and keys as Strings.
func _int_dict(source: Dictionary) -> Dictionary:
	var out := {}
	for key in source:
		out[StringName(key)] = int(source[key])
	return out


func _quest_title(quest: StringName) -> String:
	var data := Database.quest(quest)
	return data.title if data else String(quest)


func _character_name(character: StringName) -> String:
	var data := Dialogue.character(String(character))
	return data.display_name if data else String(character).capitalize()

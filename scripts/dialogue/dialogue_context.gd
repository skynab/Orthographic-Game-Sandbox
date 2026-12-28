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


## Open Juno's garage screen once this conversation closes; afterwards the
## conversation picks up again at `return_section` (in the same file), if given.
func open_garage(return_section: String = "", page: String = "upgrades") -> void:
	EventBus.garage_requested.emit(return_section, page)


func buy_upgrade(upgrade: String) -> bool:
	return GameState.buy_upgrade(StringName(upgrade))


func in_crew(character: String) -> bool:
	return GameState.in_crew(StringName(character))


func recruit(character: String) -> void:
	GameState.recruit(StringName(character))


func dismiss(character: String) -> void:
	GameState.dismiss(StringName(character))


## The story's over: the epilogue plays once this conversation closes.
func end_game(ending: String) -> void:
	GameState.end_game(StringName(ending))


## At a night camp: sleep until dawn once this conversation closes (NightCamp).
func sleep_until_dawn() -> void:
	GameState.set_flag(&"sleep_pending")


## How many nights you've made camp.
func camp_nights() -> int:
	return int(GameState.get_flag(&"camps_made", 0))


## `character` hasn't told a fireside story tonight (one a night).
func story_ready(character: String) -> bool:
	return int(GameState.get_flag(StringName("camp_%s_night" % character), 0)) < camp_nights()


## `character` has told tonight's story.
func tell_story(character: String) -> void:
	GameState.set_flag(StringName("camp_%s_night" % character), camp_nights())


func grant_perk(perk: String) -> void:
	GameState.grant_perk(StringName(perk))


func has_perk(perk: String) -> bool:
	return GameState.has_perk(StringName(perk))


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


## Ambush: ram the barricade. Plating softens it; with Sable aboard (or the ram
## plow fitted) it costs nothing. Returns the hull lost.
func ram_through() -> int:
	var free := GameState.in_crew(&"sable") or GameState.upgrade_bonus(&"ram_free") > 0.0
	var damage := 0 if free else maxi(8, 25 - GameState.upgrade_level(&"plating") * 7)
	GameState.crawler_hull = maxf(GameState.crawler_hull - damage, 0.0)
	if damage > 0:
		EventBus.toast.emit("-%d hull" % damage)
		Freight.jolt()
	return damage


## Checkpoint (the Ashway): the barrier lifts once the conversation closes.
func open_checkpoint() -> void:
	GameState.set_flag(&"checkpoint_open")


## Checkpoint: you mean to ram it (with the plow, so it costs no hull). The
## barrier snaps as you drive through, and a Depot patrol gives chase.
func ram_checkpoint() -> void:
	GameState.set_flag(&"checkpoint_ram")


## Checkpoint: turn the Crawler round and go back the way you came.
func turn_back() -> void:
	var crawler := (Engine.get_main_loop() as SceneTree).get_first_node_in_group("crawler") as Crawler
	if crawler:
		crawler.turn_around()


## Ambush: get out and fight (RoadEvents travels once the conversation ends).
func fight_ambush() -> void:
	GameState.set_flag(&"ambush_pending")


## Ambush: man the roof gun (RoadEvents starts the chase once the conversation ends).
func start_chase() -> void:
	GameState.set_flag(&"chase_pending")


# --- Freight (the boards at Marrow Gate and Lowmarket) ---

func offer_open(index: int) -> bool:
	return index < Freight.offers(Freight.current_hub).size()


func offer_label(index: int) -> String:
	var list := Freight.offers(Freight.current_hub)
	if index >= list.size():
		return ""
	var offer: Dictionary = list[index]
	return "%s%s to %s: %d scrap" % [offer.goods, " (fragile)" if offer.fragile else "", Freight.stop_name(offer.to), int(offer.pay)]


func take_offer(index: int) -> bool:
	return Freight.take(Freight.current_hub, index)


func cargo_count() -> int:
	return GameState.cargo.size()


func cargo_full() -> bool:
	return Freight.is_full()


func has_cargo(index: int) -> bool:
	return index < GameState.cargo.size()


func cargo_label(index: int) -> String:
	if index >= GameState.cargo.size():
		return ""
	var crate: Dictionary = GameState.cargo[index]
	return "%s for %s" % [crate.goods, Freight.stop_name(crate.to)]


func hand_back(index: int) -> void:
	Freight.hand_back(index)


func freight_delivered() -> int:
	return int(GameState.get_flag(&"freight_delivered", 0))


func buy_fuel(amount: float, cost: int) -> bool:
	if GameState.crawler_fuel >= GameState.crawler_max_fuel or not GameState.take_scrap(cost):
		return false
	give_fuel(amount)
	return true


## The player's med-kits (they're "full" until first changed).
func medkits() -> int:
	return GameState.player_medkits if GameState.player_medkits >= 0 else 3


func buy_medkit(cost: int) -> bool:
	if medkits() >= 3 or not GameState.take_scrap(cost):
		return false
	GameState.player_medkits = medkits() + 1
	var player := (Engine.get_main_loop() as SceneTree).get_first_node_in_group("player") as Player
	if player:
		player.medkits = GameState.player_medkits
	EventBus.toast.emit("+1 med-kit")
	return true


## A spare power cell: one more gun shot, for good.
func buy_spare_cell(cost: int) -> bool:
	if GameState.is_flag_set(&"spare_cell") or not GameState.take_scrap(cost):
		return false
	GameState.set_flag(&"spare_cell")
	var player := (Engine.get_main_loop() as SceneTree).get_first_node_in_group("player") as Player
	if player:
		player.max_ammo += 1.0
	EventBus.toast.emit("Gun: +1 shot")
	return true


func affinity(character: String) -> int:
	return GameState.get_affinity(StringName(character))


func add_affinity(character: String, amount: int) -> void:
	GameState.add_affinity(StringName(character), amount)

class_name Freight
## Courier freight: paid contracts from the freight boards at Marrow Gate,
## Lowmarket and Kiln. Take a crate (the Crawler's deck holds CAPACITY), drive it to
## its stop and stop there to deliver it. Pay goes by distance; fragile goods
## pay more, but every hard knock (a crash, a raider's ram) costs a fifth of
## their value. Only stops you've already been to are offered.
##
## The state lives in GameState (`cargo`, `freight_offers`, saved with the
## game); this is the logic and the stop table.

const CAPACITY := 2
const OFFERS := 3
## Fragile goods never drop below this share of their pay.
const MIN_CONDITION := 0.4
const JOLT := 0.2
const FRAGILE_PAY := 1.6

## Stops freight can go to: name, map ("dustway" / "reach" / "ashway") and map
## position. GATEWAYS are where the other maps join the Dustway (for pricing
## runs between maps).
const STOPS := {
	&"marrow_gate": {"name": "Marrow Gate", "map": "dustway", "at": Vector2(-130, 58)},
	&"rust_pit": {"name": "Rust Pit", "map": "dustway", "at": Vector2(109, -60)},
	&"test_track": {"name": "Old Test Track", "map": "dustway", "at": Vector2(-40, 92)},
	&"pump_station": {"name": "Pump Station", "map": "dustway", "at": Vector2(-135, -64)},
	&"tern": {"name": "The Tern", "map": "dustway", "at": Vector2(148, 58)},
	&"the_cut": {"name": "The Cut", "map": "dustway", "at": Vector2(30, -100)},
	&"spillway": {"name": "The Spillway", "map": "dustway", "at": Vector2(104, 101)},
	&"lowmarket": {"name": "Lowmarket", "map": "reach", "at": Vector2(-20, 46)},
	&"drowned_light": {"name": "The Drowned Light", "map": "reach", "at": Vector2(108, -48)},
	&"dredge_yard": {"name": "The Dredge Yard", "map": "reach", "at": Vector2(46, 84)},
	&"kiln": {"name": "Kiln", "map": "ashway", "at": Vector2(-90, -5)},
}
## map -> [where it joins the Dustway, on the Dustway; the same place on that map]:
## the Reach by the causeway, the Ashway by the pass north of the Cut.
const GATEWAYS := {
	"reach": [Vector2(176, -8), Vector2(-144, -2)],
	"ashway": [Vector2(30, -118), Vector2(-10, 96)],
}
## [goods, fragile]
const GOODS := [
	["Seed stock", false], ["Water filters", false], ["Medicine", false], ["Mail sacks", false],
	["Spare cells", false], ["Lamp oil", false], ["Rope and tackle", false], ["Salt fish", false],
	["Glassware", true], ["Radio valves", true], ["Lens glass", true],
]

## The hub whose board is open (set by FreightBoard before its conversation).
static var current_hub := &"marrow_gate"
static var _rng := RandomNumberGenerator.new()


## The open contracts on `hub`'s board, topped up to OFFERS.
static func offers(hub: StringName) -> Array:
	var key := String(hub)
	var list: Array = GameState.freight_offers.get(key, [])
	var places := destinations(hub)
	# Drop offers to places that aren't on offer any more (shouldn't happen, but saves change).
	list = list.filter(func(offer: Dictionary) -> bool: return places.has(StringName(offer.to)))
	var guard := 0
	while list.size() < OFFERS and not places.is_empty() and guard < 20:
		guard += 1
		list.append(make_offer(hub, places[_rng.randi() % places.size()]))
	GameState.freight_offers[key] = list
	return list


## Stops a board at `hub` can send freight to: visited ones, not the hub itself.
static func destinations(hub: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in STOPS:
		if id != hub and GameState.is_flag_set(StringName("visited_" + String(id))):
			out.append(id)
	return out


static func make_offer(hub: StringName, to: StringName) -> Dictionary:
	var goods: Array = GOODS[_rng.randi() % GOODS.size()]
	var fragile: bool = goods[1]
	var pay := pay_for(hub, to)
	if fragile:
		pay = roundi(pay * FRAGILE_PAY)
	return {"goods": goods[0], "to": String(to), "pay": pay, "fragile": fragile}


## Base pay from `from` to `to`: by distance (route_length()).
static func pay_for(from: StringName, to: StringName) -> int:
	return 5 + roundi(route_length(from, to) * 0.06)


## How far `from` is from `to`: straight across one map, or by way of the
## Dustway between maps (every other map joins it at its gateway).
static func route_length(from: StringName, to: StringName) -> float:
	var a: Dictionary = STOPS[from]
	var b: Dictionary = STOPS[to]
	var start: Vector2 = a.at
	var end: Vector2 = b.at
	if a.map == b.map:
		return start.distance_to(end)
	var total := 0.0
	if a.map != "dustway":
		total += start.distance_to(GATEWAYS[a.map][1])
		start = GATEWAYS[a.map][0]
	if b.map != "dustway":
		total += (GATEWAYS[b.map][1] as Vector2).distance_to(end)
		end = GATEWAYS[b.map][0]
	return total + start.distance_to(end)


static func stop_name(id: Variant) -> String:
	var stop: Dictionary = STOPS.get(StringName(str(id)), {})
	return stop.get("name", str(id))


static func is_full() -> bool:
	return GameState.cargo.size() >= CAPACITY


## Load offer `index` from `hub`'s board onto the deck. False if the deck is full.
static func take(hub: StringName, index: int) -> bool:
	var list := offers(hub)
	if is_full() or index < 0 or index >= list.size():
		return false
	var offer: Dictionary = list[index].duplicate()
	list.remove_at(index)
	offer["from"] = String(hub)
	offer["condition"] = 1.0
	GameState.cargo.append(offer)
	EventBus.toast.emit("Loaded: %s for %s" % [offer.goods, stop_name(offer.to)])
	return true


## Hand crate `index` back (no pay).
static func hand_back(index: int) -> void:
	if index >= 0 and index < GameState.cargo.size():
		var crate: Dictionary = GameState.cargo[index]
		GameState.cargo.remove_at(index)
		EventBus.toast.emit("Handed back: %s" % crate.goods)


## What crate `crate` pays now (fragile goods lose value to knocks).
static func pay_now(crate: Dictionary) -> int:
	return roundi(int(crate.pay) * float(crate.get("condition", 1.0)))


## Stopping at `stop`: deliver everything bound there. Returns the scrap paid.
static func deliver_at(stop: StringName) -> int:
	var paid := 0
	var kept: Array[Dictionary] = []
	for crate in GameState.cargo:
		if StringName(str(crate.to)) == stop:
			var pay := pay_now(crate)
			paid += pay
			EventBus.toast.emit("Delivered %s: +%d scrap" % [crate.goods, pay])
			GameState.set_flag(&"freight_delivered", int(GameState.get_flag(&"freight_delivered", 0)) + 1)
		else:
			kept.append(crate)
	if paid > 0:
		GameState.cargo = kept
		GameState.give_scrap(paid)
		AudioManager.play_sfx(&"wave_clear", -6.0)
	return paid


## A hard knock: fragile goods lose a share of their value.
static func jolt() -> void:
	for crate in GameState.cargo:
		if crate.get("fragile", false) and float(crate.condition) > MIN_CONDITION:
			crate.condition = maxf(float(crate.condition) - JOLT, MIN_CONDITION)
			EventBus.toast.emit("%s rattles: %d%%" % [crate.goods, roundi(float(crate.condition) * 100.0)])

extends Node
## Courier freight: the boards at Marrow Gate and Lowmarket, taking and handing
## back contracts, the deck limit, crates on the Crawler, saving, delivering,
## fragile goods and knocks, and pay across the two maps. Run it like the
## playthroughs:
##
##   godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/freight.tscn
##
## It ends with "PLAYTHROUGH OK" (exit code 0) or "PLAYTHROUGH FAILED: n".

const OUTPOST := "res://scenes/world/hubs/outpost.tscn"
const LOWMARKET := "res://scenes/world/hubs/lowmarket.tscn"
const OVERWORLD := "res://scenes/world/overworld/overworld.tscn"

var failures := 0
var _options: PackedStringArray = []
@onready var main: Node = $Main


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	Dialogue.choices_started.connect(func(options: PackedStringArray) -> void: _options = options)
	_run.call_deferred()


func _check(label: String, ok: bool, detail: String = "") -> void:
	print("%s  %s  %s" % ["PASS" if ok else "FAIL", label, detail])
	if not ok:
		failures += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wait_until(condition: Callable, limit: int) -> int:
	var n := 0
	while not condition.call() and n < limit:
		await _frames(1)
		n += 1
	return n


func _level() -> Node:
	return SceneLoader.current_level


func _arrive(path: String) -> Node:
	await _wait_until(func() -> bool: return not SceneLoader.is_traveling and _level() != null and _level().scene_file_path == path, 400)
	await _frames(8)
	return _level()


func _board() -> FreightBoard:
	return get_tree().get_first_node_in_group("freight_board") as FreightBoard


## Use the board, picking options that start with each of `picks` in turn
## (then "Leave it."). Returns every set of options offered.
func _use_board(picks: Array) -> Array[PackedStringArray]:
	var offered: Array[PackedStringArray] = []
	_options = []
	_board()._on_interacted(null)
	var guard := 0
	while Dialogue.is_active and guard < 200:
		guard += 1
		if Dialogue._runner.is_waiting_for_choice():
			offered.append(_options.duplicate())
			var pick: String = picks.pop_front() if not picks.is_empty() else "Leave it."
			var index := -1
			for i in _options.size():
				if _options[i].begins_with(pick):
					index = i
			if index < 0:
				print("    (no option '%s' in %s)" % [pick, _options])
				Dialogue.abort()
				break
			Dialogue.choose(index)
		else:
			Dialogue.advance()
	await _frames(2)
	return offered


func _crates_shown(root: Node) -> int:
	var crates := root.find_children("FreightCrates", "", true, false)
	if crates.is_empty():
		return -1
	var count := 0
	for crate: Node3D in (crates[0] as FreightCrates)._crates:
		if crate.visible:
			count += 1
	return count


func _run() -> void:
	await _frames(3)
	main.new_game()
	await _arrive(OUTPOST)
	for flag in ["heard_radio_intro", "gate_open"]:
		GameState.set_flag(StringName(flag))

	# --- An empty board ---------------------------------------------------------------------------------
	_check("Marrow Gate has a freight board", _board() != null and _board().hub == &"marrow_gate")
	var offered := await _use_board([])
	_check("before you've been anywhere, it has nothing on offer", offered.size() == 1 and offered[0].size() == 1, str(offered))
	_check("and says so", Freight.offers(&"marrow_gate").is_empty())

	# --- Contracts ----------------------------------------------------------------------------------------------
	for stop in ["rust_pit", "test_track", "tern", "lowmarket"]:
		GameState.set_flag(StringName("visited_" + stop))
	var offers := Freight.offers(&"marrow_gate")
	var places_ok := true
	var fragile_ok := true
	for offer: Dictionary in offers:
		places_ok = places_ok and offer.to in ["rust_pit", "test_track", "tern", "lowmarket"]
		var base := Freight.pay_for(&"marrow_gate", StringName(offer.to))
		fragile_ok = fragile_ok and int(offer.pay) == (roundi(base * Freight.FRAGILE_PAY) if offer.fragile else base)
	_check("three contracts, all to places you've been", offers.size() == 3 and places_ok, str(offers.map(func(o: Dictionary) -> String: return o.to)))
	_check("pay goes by distance, fragile goods pay more", fragile_ok and Freight.pay_for(&"marrow_gate", &"rust_pit") > Freight.pay_for(&"marrow_gate", &"test_track"))
	_check("a run into the Reach pays more than one in the Dustway", Freight.pay_for(&"marrow_gate", &"lowmarket") > Freight.pay_for(&"marrow_gate", &"tern"))

	# Make the first two contracts known ones, so the rest of the test can drive to them.
	GameState.freight_offers["marrow_gate"] = [
		{"goods": "Seed stock", "to": "rust_pit", "pay": Freight.pay_for(&"marrow_gate", &"rust_pit"), "fragile": false},
		{"goods": "Glassware", "to": "test_track", "pay": roundi(Freight.pay_for(&"marrow_gate", &"test_track") * Freight.FRAGILE_PAY), "fragile": true},
		{"goods": "Mail sacks", "to": "tern", "pay": Freight.pay_for(&"marrow_gate", &"tern"), "fragile": false},
	]
	offered = await _use_board(["Seed stock to Rust Pit", "Glassware (fragile) to Old Test Track"])
	_check("the board lists each contract with its pay", offered.size() >= 1 and offered[0].size() == 4 and offered[0][0].ends_with("scrap"), str(offered[0]) if offered.size() > 0 else "")
	_check("taking two fills the deck", GameState.cargo.size() == 2 and Freight.is_full())
	var last: PackedStringArray = offered[offered.size() - 1]
	_check("a full deck offers no more contracts, only hand-backs", not " ".join(last).contains("scrap") and " ".join(last).contains("Hand back the Seed stock for Rust Pit"), str(last))
	_check("the board refills to three", Freight.offers(&"marrow_gate").size() == 3)
	_check("the parked Crawler shows two crates, one banded fragile", _crates_shown(_level().get_node("ParkedCrawler")) == 2)

	# Hand one back, take it again.
	await _use_board(["Hand back the Seed stock"])
	_check("handing a crate back frees its slot", GameState.cargo.size() == 1 and GameState.cargo[0].goods == "Glassware")
	GameState.freight_offers["marrow_gate"][0] = {"goods": "Seed stock", "to": "rust_pit", "pay": Freight.pay_for(&"marrow_gate", &"rust_pit"), "fragile": false}
	await _use_board(["Seed stock to Rust Pit"])
	_check("and it can be taken again", GameState.cargo.size() == 2)

	# Saved with the game.
	var before: Array = Freight.offers(&"marrow_gate").map(func(o: Dictionary) -> String: return "%s>%s" % [o.goods, o.to])
	SaveManager.save_game(0)
	GameState.cargo.clear()
	GameState.freight_offers.clear()
	SaveManager.load_game(0)
	await _arrive(OUTPOST)
	_check("cargo and the board's offers are saved", GameState.cargo.size() == 2 and GameState.cargo[1].goods == "Seed stock" and Freight.offers(&"marrow_gate").map(func(o: Dictionary) -> String: return "%s>%s" % [o.goods, o.to]) == before, str(before))

	# --- Driving it there ------------------------------------------------------------------------------------
	_level().get_node("ParkedCrawler")._on_interacted(null)
	await _arrive(OVERWORLD)
	var crawler := get_tree().get_first_node_in_group("crawler") as Crawler
	_check("the Crawler carries the crates", _crates_shown(crawler) == 2)
	var hud: Node = main.get_node("UI/HUD")
	var menu: Control = main.get_node("UI/PauseMenu")
	_check("the Status page lists the freight", menu._status_page().contains("FREIGHT  2 / 2") and menu._status_page().contains("Seed stock to Rust Pit"))
	_check("the HUD marks the stops you carry freight to", hud._is_freight_stop(_level().get_node("Stops/RustPit")) and hud._is_freight_stop(_level().get_node("Stops/TestTrack")) and not hud._is_freight_stop(_level().get_node("Stops/Tern")))

	# Knocks: fragile goods lose a fifth each, down to the floor; others don't care.
	var glass: Dictionary = GameState.cargo[0]
	var full_pay := Freight.pay_now(glass)
	Dialogue._context.ram_through()
	_check("ramming an ambush knocks the glassware down to 80%", is_equal_approx(float(glass.condition), 0.8) and Freight.pay_now(glass) < full_pay, "%.2f" % float(glass.condition))
	for i in 6:
		Freight.jolt()
	_check("it never drops below 40%", is_equal_approx(float(glass.condition), Freight.MIN_CONDITION))
	_check("the seed stock doesn't mind", is_equal_approx(float(GameState.cargo[1].condition), 1.0))
	GameState.crawler_hull = GameState.crawler_max_hull

	# Deliver: stopping at the stop.
	var scrap := GameState.scrap
	var seed_pay := Freight.pay_now(GameState.cargo[1])
	_level().get_node("Stops/RustPit")._on_interacted(crawler)
	_check("stopping at Rust Pit delivers the seed stock and pays", GameState.scrap - scrap == seed_pay and GameState.cargo.size() == 1 and GameState.cargo[0].goods == "Glassware", "+%d of %d" % [GameState.scrap - scrap, seed_pay])
	_check("deliveries are counted", int(GameState.get_flag(&"freight_delivered", 0)) == 1)
	await _arrive("res://scenes/world/combat_arena.tscn")
	_check("one crate left on the parked Crawler", _crates_shown(_level().get_node("ParkedCrawler")) == 1)
	SceneLoader.change_level_to_file(OVERWORLD, "test_track")
	await _arrive(OVERWORLD)
	scrap = GameState.scrap
	var glass_pay := Freight.pay_now(GameState.cargo[0])
	_level().get_node("Stops/TestTrack")._on_interacted(get_tree().get_first_node_in_group("crawler"))
	_check("the battered glassware pays 40%", GameState.scrap - scrap == glass_pay and glass_pay == roundi(int(glass.pay) * 0.4) and GameState.cargo.is_empty(), "+%d" % (GameState.scrap - scrap))
	await _arrive("res://scenes/world/movement_course.tscn")

	# --- Lowmarket's board ---------------------------------------------------------------------------------------
	GameState.set_flag(&"visited_marrow_gate")
	GameState.set_flag(&"visited_drowned_light")
	SceneLoader.change_level_to_file(LOWMARKET, "arrival")
	await _arrive(LOWMARKET)
	_check("Lowmarket has a board too", _board() != null and _board().hub == &"lowmarket")
	var low := Freight.offers(&"lowmarket")
	var not_home := true
	for offer: Dictionary in low:
		not_home = not_home and offer.to != "lowmarket"
	_check("it never sends freight to Lowmarket itself", low.size() == 3 and not_home)
	GameState.freight_offers["lowmarket"] = [{"goods": "Salt fish", "to": "marrow_gate", "pay": Freight.pay_for(&"lowmarket", &"marrow_gate"), "fragile": false}]
	await _use_board(["Salt fish to Marrow Gate"])
	_check("salt fish for Marrow Gate, across the causeway", GameState.cargo.size() == 1 and int(GameState.cargo[0].pay) > Freight.pay_for(&"lowmarket", &"drowned_light"))
	SceneLoader.change_level_to_file(OVERWORLD, "marrow_gate")
	await _arrive(OVERWORLD)
	scrap = GameState.scrap
	_level().get_node("Stops/MarrowGate")._on_interacted(get_tree().get_first_node_in_group("crawler"))
	_check("delivered at Marrow Gate's own stop", GameState.cargo.is_empty() and GameState.scrap > scrap)
	await _arrive(OUTPOST)

	SaveManager.delete_save(0)
	print("PLAYTHROUGH OK" if failures == 0 else "PLAYTHROUGH FAILED: %d" % failures)
	AudioManager.quit_quietly(0 if failures == 0 else 1)

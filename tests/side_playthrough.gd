extends Node
## The second playthrough: the side content. The bribe through the gate, the
## hitchhiker and an ambush, the crew's two side jobs (the Tern, talking Rook
## down), the garage, fast travel, the Drowned Reach (the lighthouse and the
## Dredger), the assists, and the Free Road ending. The main jobs are marked done
## on the way (tests/playthrough.tscn plays those).
## The player is made invulnerable and fights are won by force, so this checks
## the story's wiring, not the combat. Run it headless:
##
##   godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/side_playthrough.tscn
##
## It prints one line per check and ends with "PLAYTHROUGH OK" (exit code 0) or
## "PLAYTHROUGH FAILED: n" (exit code n). It deletes its save when it's done.

const OUTPOST := "res://scenes/world/hubs/outpost.tscn"
const OVERWORLD := "res://scenes/world/overworld/overworld.tscn"
const ARENA := "res://scenes/world/combat_arena.tscn"
const STATION := "res://scenes/world/zones/pump_station.tscn"
const SPILLWAY := "res://scenes/world/zones/spillway.tscn"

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


func _player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player


func _crawler() -> Crawler:
	return get_tree().get_first_node_in_group("crawler") as Crawler


func _level() -> Node:
	return SceneLoader.current_level


func _objective() -> String:
	return main.get_node("UI/HUD").current_objective()


## Wait out a travel to `path`, then make the courier untouchable there.
func _arrive(path: String) -> Node:
	await _wait_until(func() -> bool: return not SceneLoader.is_traveling and _level() != null and _level().scene_file_path == path, 400)
	await _frames(8)
	var player := _player()
	if player:
		player.is_invulnerable = true
	return _level()


## Talk to someone (an Npc or a TalkSpot), picking choices by their first words.
func _talk(who: Node, picks: Array) -> PackedStringArray:
	var offered := PackedStringArray()
	_options = []
	who._on_interacted(_player() if _player() else _crawler())
	var guard := 0
	while Dialogue.is_active and guard < 300:
		guard += 1
		if Dialogue._runner.is_waiting_for_choice():
			offered.append(" | ".join(_options))
			var pick: String = picks.pop_front() if not picks.is_empty() else ""
			var index := -1
			for i in _options.size():
				if pick != "" and _options[i].begins_with(pick):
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


func _drive_off() -> Node:
	_level().get_node("ParkedCrawler")._on_interacted(_player())
	return await _arrive(OVERWORLD)


func _stop_at(stop: String, path: String) -> Node:
	_level().get_node("Stops/" + stop)._on_interacted(_crawler())
	return await _arrive(path)


## Win the current fight: hurt everything until nothing's left (or `done` says so).
func _win(done: Callable, limit: int = 2400) -> void:
	var n := 0
	while not done.call() and n < limit:
		for node in get_tree().get_nodes_in_group("enemy"):
			var enemy := node as Enemy
			if enemy and enemy.is_inside_tree() and not enemy.health.is_dead() and not enemy.is_invulnerable and enemy.state_machine.current_name() != &"Dormant":
				enemy.health.take_damage(DamageInfo.create(99, Vector3.ZERO, null))
		await _frames(1)
		n += 1


## Turn the pipe puzzle's tiles to carry water from the inlet to the outlet,
## the way a player would: follow the water, trying each turn of the next tile.
func _route(puzzle: PipePuzzle, cell: Vector2i, entry: int, visited: Dictionary) -> bool:
	if visited.has(cell) or not puzzle._tiles.has(cell) or puzzle._tiles[cell].type == "X":
		return false
	for k in 4:
		var opens := puzzle.openings(cell)
		if opens.has(entry):
			if cell == puzzle.outlet and opens.has(puzzle.outlet_side):
				return true
			var seen := visited.duplicate()
			seen[cell] = true
			for side in opens:
				if side != entry and _route(puzzle, cell + PipePuzzle.STEP[side], (side + 2) % 4, seen):
					return true
		puzzle.turn(cell)
		if puzzle.is_solved:
			return true
	return false


func _drive_to(stop: String, path: String) -> Node:
	_level().get_node("Stops/" + stop)._on_interacted(_crawler())
	return await _arrive(path)


## Run a road event's conversation, picking choices.
func _road_event(event: String, picks: Array) -> void:
	var events := get_tree().get_first_node_in_group("road_events") as RoadEvents
	events.trigger(event)
	var guard := 0
	while Dialogue.is_active and guard < 200:
		guard += 1
		if Dialogue._runner.is_waiting_for_choice():
			var pick: String = picks.pop_front() if not picks.is_empty() else ""
			var index := -1
			for i in _options.size():
				if pick != "" and _options[i].begins_with(pick):
					index = i
			if index < 0:
				print("    (no option '%s' in %s)" % [pick, _options])
				Dialogue.abort()
				break
			Dialogue.choose(index)
		else:
			Dialogue.advance()
	await _frames(3)


func _camp_npc(id: String) -> Npc:
	var camp := get_tree().get_first_node_in_group("crew_camp") as CrewCamp
	return camp.members.get(StringName(id)) if camp else null


func _run() -> void:
	await _frames(3)
	main.new_game()
	await _arrive(OUTPOST)

	# --- The other way through the gate: work for Tobin, bribe Ilse --------------------------
	await _talk(_level().get_node("Tobin"), ["Got any work?", "See you around."])
	await _talk(_level().get_node("Ilse"), ["Twenty scrap says it opens."])
	_check("a bribe opens the gate too", GameState.is_flag_set(&"gate_open") and GameState.scrap == 5 and GameState.get_affinity(&"ilse") == -1)
	await _talk(_level().get_node("Juno"), ["Want to come with me?", "Thanks, Juno."])
	await _drive_off()

	# --- The road: the hitchhiker and an ambush -------------------------------------------------
	await _road_event("hitchhiker", ["Hop in."])
	_check("the hitchhiker: Sable joins", GameState.in_crew(&"sable"))
	await _road_event("ambush", ["Floor it."])
	_check("an ambush, rammed: Sable's bolts, no hull lost", GameState.is_flag_set(&"sable_covered") and GameState.crawler_hull == GameState.crawler_max_hull)

	# --- Juno's side job: the Tern ---------------------------------------------------------------
	await _drive_to("RustPit", ARENA)
	var juno := _camp_npc("juno")
	_check("the crew stay aboard at Rust Pit (it's a fight)", juno == null)
	_level().get_node("WaveDirector").stop()
	await _drive_off()
	await _drive_to("PumpStation", STATION)
	juno = _camp_npc("juno")
	await _talk(juno, ["Tell me about your mum", "We could go", "Let's get moving."])
	var sable := _camp_npc("sable")
	await _talk(sable, ["Why'd you leave", "Then let's go", "Thanks for watching", "Let's go."])
	_check("the crew's stories start two side jobs", GameState.quest_stage(&"juno_tern") == 0 and GameState.quest_stage(&"sable_rook") == 0 and GameState.get_affinity(&"sable") == 3)
	await _drive_off()
	await _drive_to("Tern", "res://scenes/world/zones/tern_wreck.tscn")
	await _talk(_level().get_node("TernRear"), ["Unbolt the governor."])
	await _talk(_level().get_node("Salvage"), [])
	await _talk(_camp_npc("juno"), ["It's yours."])
	_check("the Tern: the governor fitted, Juno trusts you", GameState.is_quest_done(&"juno_tern") and GameState.has_perk(&"governor") and GameState.get_affinity(&"juno") >= 3)
	_check("and the armour plate salvaged", GameState.item_count(&"salvage_plate") == 1)

	# --- Sable's side job: talk Rook down ----------------------------------------------------------
	await _drive_off()
	await _drive_to("TheCut", "res://scenes/world/zones/rooks_cut.tscn")
	await _talk(_level().get_node("Rook"), ["Sable, talk to him."])
	_check("Rook talked down: the road is clear", GameState.is_flag_set(&"rook_talked") and GameState.is_quest_done(&"sable_rook") and GameState.has_perk(&"open_road"))

	# --- The garage and fast travel -------------------------------------------------------------------
	await _drive_off()
	await _drive_to("MarrowGate", OUTPOST)
	GameState.give_scrap(400)
	var garage: Control = main.get_node("UI/Garage")
	await _talk(_level().get_node("Juno"), ["Can you upgrade the Crawler?"])
	await _frames(3)
	_check("Juno's garage opens from her menu", garage.visible)
	for id in [&"plating", &"plating", &"plow", &"armour", &"tank"]:
		garage.column = Database.BRANCHES.find(Database.upgrade(id).branch)
		garage.row = Database.upgrade(id).tier
		garage.fit()
	_check("the garage fits a hull branch, the plate used up", GameState.upgrade_level(&"armour") == 1 and GameState.item_count(&"salvage_plate") == 0)
	garage.close()
	await _frames(3)
	Dialogue.abort()
	await _drive_off()
	var menu: Control = main.get_node("UI/PauseMenu")
	menu.open()
	menu._on_chosen(menu.PAGES.find("Travel"))
	var names: Array = menu._destinations.map(func(d: Dictionary) -> String: return d.name)
	_check("fast travel offers the stops visited so far", names.has("Rust Pit") and names.has("The Cut") and names.has("The Tern"), str(names))
	menu._on_chosen(names.find("The Tern"))
	await _arrive(OVERWORLD)
	_check("and drives there", _crawler().global_position.distance_to(_level().get_node("Stops/TernExit").global_position) < 1.0)

	# --- The Drowned Reach -----------------------------------------------------------------------------
	await _drive_to("Causeway", "res://scenes/world/overworld/reach.tscn")
	await _drive_to("Lowmarket", "res://scenes/world/hubs/lowmarket.tscn")
	await _talk(_level().get_node("Nell"), ["What's the tower", "I'll do it.", "See you, Nell."])
	_level().get_node("ParkedCrawler")._on_interacted(_player())
	await _arrive("res://scenes/world/overworld/reach.tscn")
	await _drive_to("DrownedLight", "res://scenes/world/zones/drowned_light.tscn")
	await _talk(_level().get_node("ValveWest"), ["Heave it round."])
	await _talk(_level().get_node("ValveEast"), ["Heave it round."])
	await _frames(60)
	await _talk(_level().get_node("LampWorks"), ["Pull the chain"])
	_check("the Drowned Light is lit", GameState.is_flag_set(&"lamp_lit") and GameState.quest_stage(&"drowned_light") == 3)
	_level().get_node("ParkedCrawler")._on_interacted(_player())
	await _arrive("res://scenes/world/overworld/reach.tscn")
	await _drive_to("Lowmarket", "res://scenes/world/hubs/lowmarket.tscn")
	await _talk(_level().get_node("Nell"), ["Anything else", "I'll stop it.", "See you, Nell."])
	_check("Nell's charts, and her second job", GameState.has_perk(&"charts") and GameState.quest_stage(&"dredger") == 0)
	_level().get_node("ParkedCrawler")._on_interacted(_player())
	await _arrive("res://scenes/world/overworld/reach.tscn")
	await _drive_to("DredgeYard", "res://scenes/world/zones/dredge_yard.tscn")
	var dredger: Enemy = _level().get_node("Enemies/Dredger")
	_player().arrive_at(_level().get_node("BossTrigger").global_transform)
	await _wait_until(func() -> bool: return dredger.is_awake(), 120)
	await _frames(100)
	await _win(func() -> bool: return GameState.is_flag_set(&"dredger_cleared"))
	await _frames(60)
	_check("the Dredger is scrap", GameState.is_flag_set(&"dredger_cleared") and GameState.quest_stage(&"dredger") == 2)
	_level().get_node("ParkedCrawler")._on_interacted(_player())
	await _arrive("res://scenes/world/overworld/reach.tscn")
	await _drive_to("Lowmarket", "res://scenes/world/hubs/lowmarket.tscn")
	await _talk(_level().get_node("Nell"), ["See you, Nell."])
	_check("the Wreckers scatter", GameState.is_quest_done(&"dredger") and GameState.has_perk(&"wreckers"))

	# --- Assists ---------------------------------------------------------------------------------------
	Settings.assist_health = true
	Settings.assist_windups = true
	Settings.apply()
	_check("assist health: three more pips", _player().health.max_health == 8)
	_check("assist wind-ups: half as long again", is_equal_approx(Settings.windup_scale(), 1.5))
	Settings.assist_health = false
	Settings.assist_windups = false
	Settings.apply()
	_check("and back", _player().health.max_health == 5)

	# --- The main jobs (the first playthrough covers them), then the Free Road --------------------------
	for quest in [&"north_road", &"pressure_drop"]:
		GameState.start_quest(quest)
		GameState.complete_quest(quest)
	GameState.start_quest(&"spillway")
	GameState.give_item(&"sealed_crate")
	GameState.set_flag(&"spillway_known")
	GameState.set_quest_stage(&"spillway", 1)
	_level().get_node("ParkedCrawler")._on_interacted(_player())
	await _arrive("res://scenes/world/overworld/reach.tscn")
	await _drive_to("Causeway", OVERWORLD)
	await _drive_to("Spillway", SPILLWAY)
	await _talk(_level().get_node("Vell"), ["What's in the crate?", "The towns need that water.", "Then I'm not delivering it."])
	await _frames(5)
	_check("refusing Vell: Rook's crew come to help", GameState.is_flag_set(&"rook_helping") and _level().get_node("Rook").visible)
	await _win(func() -> bool: return GameState.is_flag_set(&"guards_cleared"))
	await _frames(20)
	await _talk(_level().get_node("SluiceConsole"), ["Juno, can you lock"])
	_check("Juno welds the gates: the Free Road", GameState.ending() == &"free_road")
	var epilogue: Control = main.get_node("UI/Epilogue")
	await _wait_until(func() -> bool: return epilogue.visible, 120)
	var text := " ".join(epilogue.cards)
	_check("the epilogue remembers the run", "Juno's welds held" in text and "a tern, for her mum" in text and "Rook runs water" in text and "Ilse still watches the north road for a green truck" in text)
	while epilogue.visible and epilogue.index <= epilogue.cards.size():
		await _frames(30)
		epilogue._alpha = 1.0
		epilogue._next()
	await _wait_until(func() -> bool: return main.get_node("UI/TitleMenu").visible, 300)
	SaveManager.delete_save()
	if failures == 0:
		print("PLAYTHROUGH OK")
	else:
		print("PLAYTHROUGH FAILED: %d" % failures)
	AudioManager.quit_quietly(failures)

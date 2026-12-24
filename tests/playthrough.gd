extends Node
## A full playthrough, new game to an ending, driven through the game's own
## interactions (conversations, stops, the parked Crawler, the puzzle, fights).
## The player is made invulnerable and fights are won by force, so this checks
## the story's wiring, not the combat. Run it headless:
##
##   godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/playthrough.tscn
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


func _run() -> void:
	await _frames(3)
	_check("the game opens on the title screen", main.get_node("UI/TitleMenu").visible)
	main.new_game()
	await _arrive(OUTPOST)
	_check("a new game starts at Marrow Gate", _level().scene_file_path == OUTPOST and GameState.quest_stage(&"north_road") == 0)
	await _frames(240)
	_check("the Depot radios in", GameState.is_flag_set(&"heard_radio_intro"))

	# --- Marrow Gate ------------------------------------------------------------------------
	await _talk(_level().get_node("Tobin"), ["Got any work?", "What's the deal", "See you around."])
	_check("Tobin: a job and a rumour", GameState.scrap == 25 and GameState.is_flag_set(&"knows_marten"))
	await _talk(_level().get_node("Ilse"), ["Your brother's out"])
	_check("promising to find Marten opens the gate", GameState.is_flag_set(&"gate_open") and GameState.quest_stage(&"marten") == 0 and GameState.quest_stage(&"north_road") == 1)
	await _talk(_level().get_node("Juno"), ["Want to come with me?", "Thanks, Juno."])
	_check("Juno joins the crew", GameState.in_crew(&"juno"))
	_check("the HUD says where to go", _objective().begins_with("Drive north-east"), _objective())
	await _drive_off()
	_check("the parked Crawler drives out onto the overworld", _crawler() != null and _crawler().global_position.distance_to(_level().get_node("Stops/MarrowGateExit").global_position) < 1.0)

	# --- The road and Rust Pit ----------------------------------------------------------------
	await _talk(_level().get_node("Landmarks/Wreck"), ["Look for the driver.", "Strip it for parts.", "Drive on."])
	_check("the wreck: Marten's note", GameState.item_count(&"marten_note") == 1 and GameState.quest_stage(&"marten") == 1)
	await _stop_at("RustPit", ARENA)
	_check("Rust Pit: clear the scrappers", GameState.quest_stage(&"north_road") == 2)
	var director: WaveDirector = _level().get_node("WaveDirector")
	await _win(func() -> bool: return director.is_finished())
	await _frames(30)
	_check("three waves cleared: package delivered, paid", GameState.is_quest_done(&"north_road") and GameState.quest_stage(&"pressure_drop") == 0 and GameState.item_count(&"depot_package") == 0)
	await _drive_off()
	await _stop_at("MarrowGate", OUTPOST)
	await _talk(_level().get_node("Ilse"), ["Show her Marten's note."])
	_check("Ilse gets the note", GameState.is_quest_done(&"marten") and GameState.is_flag_set(&"told_ilse"))
	await _talk(_level().get_node("Wen"), ["What's the job?"])
	_check("Wen's next job: the medical crate", GameState.item_count(&"medical_crate") == 1 and GameState.quest_stage(&"pressure_drop") == 1)

	# --- The Pump Station ---------------------------------------------------------------------
	await _drive_off()
	await _stop_at("PumpStation", STATION)
	_check("the Pump Station: get the pressure up", GameState.quest_stage(&"pressure_drop") == 2)
	var puzzle: PipePuzzle = _level().get_node("PipePuzzle")
	_route(puzzle, puzzle.inlet, puzzle.inlet_side, {})
	await _frames(30)
	_check("the pipes route around the cracked junction", GameState.is_flag_set(&"station_pressure") and GameState.quest_stage(&"pressure_drop") == 3)
	var sump: Enemy = _level().get_node("Enemies/SumpEngine")
	_player().arrive_at(_level().get_node("BossTrigger").global_transform)
	await _wait_until(func() -> bool: return sump.is_awake(), 120)
	_check("walking into the sump wakes the Sump Engine", sump.is_awake() and GameState.is_flag_set(&"sump_fight"))
	await _frames(100)
	await _win(func() -> bool: return GameState.is_flag_set(&"sump_cleared"))
	await _frames(120)
	_check("the Sump Engine falls", GameState.is_flag_set(&"sump_cleared") and GameState.quest_stage(&"pressure_drop") == 4)
	_player().arrive_at(Transform3D(Basis(), _level().get_node("Marten").global_position + Vector3(0, 0, 2)))
	await _frames(10)
	await _talk(_level().get_node("Marten"), ["A courier. I brought medicine.", "Come with me."])
	_check("the crate reaches Marten; he comes along", GameState.is_quest_done(&"pressure_drop") and GameState.in_crew(&"marten") and GameState.quest_stage(&"spillway") == 0)

	# --- Home, and the last job ----------------------------------------------------------------
	await _drive_off()
	await _stop_at("MarrowGate", OUTPOST)
	await _talk(_level().get_node("Ilse"), [])
	_check("Ilse and Marten, reunited", GameState.is_flag_set(&"marten_home") and not GameState.in_crew(&"marten"))
	await _talk(_level().get_node("Wen"), ["What's the job?"])
	_check("Wen's last job: the sealed crate", GameState.item_count(&"sealed_crate") == 1 and GameState.quest_stage(&"spillway") == 1)
	await _drive_off()
	_check("the Spillway is on the map", _level().get_node("Stops/Spillway").visible)
	await _stop_at("Spillway", SPILLWAY)
	_check("the Spillway: deliver to the Depot's agent", GameState.quest_stage(&"spillway") == 2)
	await _talk(_level().get_node("ShippingBoard"), [])
	_check("the shipping board: what's in the crate", GameState.is_flag_set(&"knows_seal"))
	await _talk(_level().get_node("Vell"), ["The towns need that water.", "Then I'm not delivering it."])
	await _frames(5)
	var guards: WaveDirector = _level().get_node("Guards")
	_check("refusing Vell brings the Depot's guards", GameState.quest_stage(&"spillway") == 3 and guards.phase != WaveDirector.Phase.STOPPED)
	await _win(func() -> bool: return GameState.is_flag_set(&"guards_cleared"))
	await _frames(20)
	_check("the guards are beaten: on to the sluice", GameState.quest_stage(&"spillway") == 4)
	await _talk(_level().get_node("SluiceConsole"), ["Drop the seal charge"])
	_check("an ending: water for the towns", GameState.ending() == &"towns" and GameState.is_quest_done(&"spillway"))

	# --- The epilogue, and after -----------------------------------------------------------------
	var epilogue: Control = main.get_node("UI/Epilogue")
	await _wait_until(func() -> bool: return epilogue.visible, 120)
	var cards: int = epilogue.cards.size()
	_check("the epilogue plays", epilogue.visible and cards >= 6, "%d cards" % cards)
	while epilogue.visible and epilogue.index <= epilogue.cards.size():
		await _frames(30)
		epilogue._alpha = 1.0
		epilogue._next()
	await _wait_until(func() -> bool: return not epilogue.visible and main.get_node("UI/TitleMenu").visible, 300)
	var save := SaveManager.read_save()
	_check("then the title, with the game saved at Marrow Gate", main.get_node("UI/TitleMenu").visible and save.get("location", {}).get("level", "") == OUTPOST)
	main.continue_game()
	await _arrive(OUTPOST)
	_check("Continue: keep playing after the ending", _level().scene_file_path == OUTPOST and GameState.ending() == &"towns")
	SaveManager.delete_save()
	if failures == 0:
		print("PLAYTHROUGH OK")
	else:
		print("PLAYTHROUGH FAILED: %d" % failures)
	AudioManager.quit_quietly(failures)

extends Node
## Edge cases the two playthroughs don't reach: dying in every kind of fight
## zone (each must restart cleanly, with the courier back on full health and a
## boss fight reset), and the Depot's ending. Run it like the playthroughs:
##
##   godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/edge_cases.tscn
##
## It ends with "PLAYTHROUGH OK" (exit code 0) or "PLAYTHROUGH FAILED: n".

const OUTPOST := "res://scenes/world/hubs/outpost.tscn"
const OVERWORLD := "res://scenes/world/overworld/overworld.tscn"
const ARENA := "res://scenes/world/combat_arena.tscn"
const STATION := "res://scenes/world/zones/pump_station.tscn"
const SPILLWAY := "res://scenes/world/zones/spillway.tscn"
const FIGHT_ZONES := [
	"res://scenes/world/combat_arena.tscn", "res://scenes/world/zones/ambush.tscn",
	"res://scenes/world/zones/pump_station.tscn", "res://scenes/world/zones/tern_wreck.tscn",
	"res://scenes/world/zones/rooks_cut.tscn", "res://scenes/world/zones/spillway.tscn",
	"res://scenes/world/zones/drowned_light.tscn", "res://scenes/world/zones/dredge_yard.tscn",
]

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


func _die_in(path: String) -> bool:
	SceneLoader.change_level_to_file(path, "arrival")
	await _arrive(path)
	var before := _level().get_instance_id()
	var player := _player()
	player.is_invulnerable = false
	player.health.take_damage(DamageInfo.create(99, Vector3.ZERO, null))
	await _wait_until(func() -> bool: return _level() != null and _level().get_instance_id() != before and _player() != null, 600)
	await _frames(10)
	var again := _level()
	return again.get_instance_id() != before and again.scene_file_path == path and _player() != null and not _player().health.is_dead() \
			and _player().health.health == _player().health.max_health


func _run() -> void:
	await _frames(3)
	main.new_game()
	await _arrive(OUTPOST)
	for flag in ["heard_radio_intro", "gate_open"]:
		GameState.set_flag(StringName(flag))

	# --- Dying restarts every fight zone cleanly ----------------------------------------------------
	for path: String in FIGHT_ZONES:
		var ok: bool = await _die_in(path)
		_check("dying in %s restarts it, on full health" % path.get_file().get_basename(), ok)
	# Mid-boss deaths reset the fight.
	GameState.set_flag(&"station_pressure")
	SceneLoader.change_level_to_file(STATION, "arrival")
	await _arrive(STATION)
	_player().arrive_at(_level().get_node("BossTrigger").global_transform)
	await _wait_until(func() -> bool: return GameState.is_flag_set(&"sump_fight"), 120)
	var ok: bool = await _die_in(STATION)
	_check("dying to the Sump Engine: it sleeps again, the sump open", ok and not GameState.is_flag_set(&"sump_fight") and _level().get_node("Enemies/SumpEngine").state_machine.current_name() == &"Dormant")
	GameState.set_flag(&"vell_refused")
	GameState.set_flag(&"vell_gone")
	ok = await _die_in(SPILLWAY)
	_check("dying to the Depot's guards: the fight starts over", ok and (_level().get_node("Guards") as WaveDirector).phase != WaveDirector.Phase.STOPPED)
	GameState.set_flag(&"vell_refused", false)
	GameState.set_flag(&"vell_gone", false)

	# --- The Depot's ending -----------------------------------------------------------------------
	for quest in [&"north_road", &"pressure_drop"]:
		GameState.start_quest(quest)
		GameState.complete_quest(quest)
	GameState.recruit(&"juno")
	GameState.recruit(&"sable")
	GameState.start_quest(&"spillway")
	GameState.set_quest_stage(&"spillway", 1)
	GameState.give_item(&"sealed_crate")
	SceneLoader.change_level_to_file(SPILLWAY, "arrival")
	await _arrive(SPILLWAY)
	var scrap := GameState.scrap
	await _talk(_level().get_node("Vell"), ["Here. It's yours."])
	_check("handing it over: the Depot's courier, +300, Sable leaves", GameState.ending() == &"depot" and GameState.scrap == scrap + 300 and not GameState.in_crew(&"sable"))
	var epilogue: Control = main.get_node("UI/Epilogue")
	await _wait_until(func() -> bool: return epilogue.visible, 120)
	var text := " ".join(epilogue.cards)
	_check("its epilogue: the gates close, Sable rides off", "The north gates closed at dawn" in text and "Sable left at the Spillway" in text)
	while epilogue.visible and epilogue.index <= epilogue.cards.size():
		await _frames(30)
		epilogue._alpha = 1.0
		epilogue._next()
	await _wait_until(func() -> bool: return main.get_node("UI/TitleMenu").visible, 300)
	_check("the title remembers the ending", "Depot" in main.get_node("UI/TitleMenu")._info.text)
	main.continue_game()
	await _arrive(OUTPOST)
	await _talk(_level().get_node("Wen"), [])
	_check("afterwards, Wen's still working for the Depot", GameState.ending() == &"depot")
	SaveManager.delete_save()
	if failures == 0:
		print("PLAYTHROUGH OK")
	else:
		print("PLAYTHROUGH FAILED: %d" % failures)
	AudioManager.quit_quietly(failures)

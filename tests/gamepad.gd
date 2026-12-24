extends Node
## Gamepad only (as on a Steam Deck): the title and its save slots, the pause
## menu, the map button, Options, a conversation, Juno's garage, fast travel
## and the epilogue, all driven by gamepad button events and nothing else.
## Also checks the three save slots. Run it like the playthroughs:
##
##   godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/gamepad.tscn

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


## Press and release a gamepad button (held for two frames).
func _pad(button: JoyButton) -> void:
	var press := InputEventJoypadButton.new()
	press.button_index = button
	press.pressed = true
	Input.parse_input_event(press)
	await _frames(2)
	var release := InputEventJoypadButton.new()
	release.button_index = button
	release.pressed = false
	Input.parse_input_event(release)
	await _frames(2)


func _press_times(button: JoyButton, times: int) -> void:
	for i in times:
		await _pad(button)


## Down the menu to the entry whose label starts with `text`, then A.
func _pick(menu: MenuList, text: String) -> bool:
	for i in menu._labels.size() + 1:
		if menu._labels[menu.selected].begins_with(text):
			await _pad(JOY_BUTTON_A)
			return true
		await _pad(JOY_BUTTON_DPAD_DOWN)
	return false


func _run() -> void:
	await _frames(3)
	for slot in SaveManager.SLOTS:
		SaveManager.delete_save(slot)
	var title: Control = main.get_node("UI/TitleMenu")
	main._show_title()
	await _frames(3)

	# --- Title: New game, slot 2 -------------------------------------------------------------
	_check("a fresh title: New game first, no Continue", title._menu._labels[0] == "New game")
	await _pick(title._menu, "New game")
	_check("New game lists the slots", title.picking == "new" and title._menu._labels.size() == SaveManager.SLOTS + 1)
	await _pick(title._menu, "Slot 2")
	await _arrive(OUTPOST)
	_check("slot 2: a new game at Marrow Gate", SaveManager.current_slot == 1 and _level().scene_file_path == OUTPOST)
	for flag in ["heard_radio_intro", "hint_move", "hint_pause"]:
		GameState.set_flag(StringName(flag))

	# --- A conversation, on the pad -------------------------------------------------------------
	var tobin: Npc = _level().get_node("Tobin")
	_player().arrive_at(Transform3D(Basis(), tobin.global_position + Vector3(0, 0, 1.6)))
	await _frames(10)
	await _pad(JOY_BUTTON_B)  # interact
	_check("B talks to Tobin", Dialogue.is_active and Dialogue.partner == tobin)
	var guard := 0
	while Dialogue.is_active and not Dialogue._runner.is_waiting_for_choice() and guard < 20:
		await _pad(JOY_BUTTON_A)
		guard += 1
	var box: Control = main.get_node("UI/DialogBox")
	var menu: MenuList = box._choices if "_choices" in box else null
	await _press_times(JOY_BUTTON_DPAD_DOWN, 1)
	await _pad(JOY_BUTTON_A)  # "Got any work?"
	guard = 0
	while Dialogue.is_active and guard < 30:
		if Dialogue._runner.is_waiting_for_choice():
			await _press_times(JOY_BUTTON_DPAD_UP, 4)
			await _press_times(JOY_BUTTON_DPAD_DOWN, 3)  # "See you around."
		await _pad(JOY_BUTTON_A)
		guard += 1
	_check("the D-pad and A pick choices: Tobin's job paid", GameState.scrap == 25 and not Dialogue.is_active, "scrap %d" % GameState.scrap)

	# --- Pause menu, Options, the map button ---------------------------------------------------------
	var pause: Control = main.get_node("UI/PauseMenu")
	await _pad(JOY_BUTTON_START)
	_check("Start pauses", pause.visible and get_tree().paused)
	await _pick(pause._menu, "Options")
	var options: Control = main.get_node("UI/OptionsMenu")
	_check("A opens Options", options.visible)
	var shake := Settings.screen_shake
	await _press_times(JOY_BUTTON_DPAD_DOWN, 3)
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	_check("the D-pad changes a setting (screen shake)", Settings.screen_shake != shake)
	Settings.screen_shake = shake
	await _pad(JOY_BUTTON_B)
	await _frames(3)
	_check("B backs out of Options to the pause menu", not options.visible and pause.visible)
	await _pad(JOY_BUTTON_START)
	await _frames(2)
	_check("Start resumes", not pause.visible and not get_tree().paused)
	await _pad(JOY_BUTTON_BACK)
	_check("Back / View opens the map", pause.visible and pause._map.visible)
	await _pad(JOY_BUTTON_BACK)
	_check("and closes it", not pause.visible)

	# --- Juno's garage --------------------------------------------------------------------------
	GameState.give_scrap(200)
	var juno: Npc = _level().get_node("Juno")
	_player().arrive_at(Transform3D(Basis(), juno.global_position + Vector3(0, 0, 1.6)))
	await _frames(10)
	await _pad(JOY_BUTTON_B)
	guard = 0
	while Dialogue.is_active and guard < 40:
		if Dialogue._runner.is_waiting_for_choice():
			await _press_times(JOY_BUTTON_DPAD_UP, 6)
			var options_now: PackedStringArray = box._choice_texts if "_choice_texts" in box else PackedStringArray()
			var downs := 0
			for i in 6:
				if Dialogue._runner._option_texts()[min(i, Dialogue._runner._option_texts().size() - 1)].begins_with("Can you upgrade"):
					downs = i
					break
			await _press_times(JOY_BUTTON_DPAD_DOWN, downs)
		await _pad(JOY_BUTTON_A)
		guard += 1
	await _frames(4)
	var garage: Control = main.get_node("UI/Garage")
	_check("the garage opens from Juno's menu", garage.visible)
	await _pad(JOY_BUTTON_A)
	_check("A fits Engine tune 1", GameState.upgrade_level(&"engine") == 1)
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	await _pad(JOY_BUTTON_A)
	_check("D-pad right, A: Hull plating 1", GameState.upgrade_level(&"plating") == 1)
	await _pad(JOY_BUTTON_B)
	await _frames(4)
	_check("B leaves the garage, back to Juno", not garage.visible and Dialogue.is_active)
	Dialogue.abort()
	await _frames(3)

	# --- Fast travel ------------------------------------------------------------------------------
	GameState.set_flag(&"gate_open")
	GameState.set_flag(&"visited_rust_pit")
	_level().get_node("ParkedCrawler")._on_interacted(_player())
	await _arrive(OVERWORLD)
	await _pad(JOY_BUTTON_START)
	await _pick(pause._menu, "Travel")
	_check("Travel lists Rust Pit", pause._traveling_menu and pause._menu._labels[0] == "Rust Pit")
	await _pad(JOY_BUTTON_A)
	await _arrive(OVERWORLD)
	_check("A drives there", _crawler().global_position.distance_to(_level().get_node("Stops/RustPitExit").global_position) < 1.0)

	# --- Slots ------------------------------------------------------------------------------------
	SaveManager.save_game()
	_check("it saved to slot 2", SaveManager.has_save(1) and not SaveManager.has_save(0))
	main.return_to_title()
	await _frames(3)
	_check("the title now offers Continue and Load", title._menu._labels[0] == "Continue" and title._menu._labels.has("Load"))
	await _pick(title._menu, "New game")
	await _pick(title._menu, "Slot 2")
	_check("a used slot asks before it's overwritten", title.picking == "new" and "overwrite" in title._menu._labels[1])
	await _pad(JOY_BUTTON_B)
	await _frames(2)
	_check("B backs out of the slot list", title.picking == "")
	await _pick(title._menu, "Load")
	_check("Load lists only used slots", title._menu._labels.size() == 2 and title._menu._labels[0].begins_with("Slot 2"))
	await _pad(JOY_BUTTON_A)
	await _arrive(OVERWORLD)
	_check("loading slot 2 puts you back on the road", _level().scene_file_path == OVERWORLD and SaveManager.current_slot == 1)

	# --- Rumble -------------------------------------------------------------------------------------
	InputMode._set_gamepad(true)
	Settings.rumble = 1.0
	GameFeel.last_rumble = [0.0, 0.0]
	GameFeel.shake(7.0)
	var full_strength: float = GameFeel.last_rumble[0]
	_check("a crash's shake rumbles the pad", full_strength > 0.8 and float(GameFeel.last_rumble[1]) > 0.2, str(GameFeel.last_rumble))
	options.open()
	_check("Options has a Rumble row", options._items.has(&"rumble"))
	options._adjust(&"rumble", -1)
	_check("one step down: Low", is_equal_approx(Settings.rumble, 0.5))
	GameFeel.shake(7.0)
	_check("Low rumbles half as hard", is_equal_approx(float(GameFeel.last_rumble[0]), full_strength * 0.5), str(GameFeel.last_rumble))
	options._adjust(&"rumble", -1)
	GameFeel.last_rumble = [0.0, 0.0]
	GameFeel.shake(7.0)
	_check("Off: no rumble", Settings.rumble == 0.0 and float(GameFeel.last_rumble[0]) == 0.0)
	options.close()
	Settings.load_settings()
	_check("the rumble setting is saved", Settings.rumble == 0.0)
	Settings.rumble = 1.0
	Settings.screen_shake = 0.0
	GameFeel.shake(7.0)
	_check("screen shake off still rumbles (they're separate)", float(GameFeel.last_rumble[0]) > 0.8)
	Settings.screen_shake = 1.0
	GameFeel.last_rumble = [0.0, 0.0]
	InputMode._set_gamepad(false)
	GameFeel.shake(7.0)
	_check("on mouse and keyboard nothing rumbles", float(GameFeel.last_rumble[0]) == 0.0)
	InputMode._set_gamepad(true)
	Settings.save_settings()
	await _frames(2)

	# --- The epilogue ------------------------------------------------------------------------------
	GameState.end_game(&"towns")
	var epilogue: Control = main.get_node("UI/Epilogue")
	await _wait_until(func() -> bool: return epilogue.visible, 60)
	guard = 0
	while epilogue.visible and guard < 60:
		await _frames(50)
		await _pad(JOY_BUTTON_A)
		guard += 1
	await _wait_until(func() -> bool: return title.visible, 300)
	_check("A steps through the epilogue to the title", title.visible and not epilogue.visible)
	for slot in SaveManager.SLOTS:
		SaveManager.delete_save(slot)
	if failures == 0:
		print("PLAYTHROUGH OK")
	else:
		print("PLAYTHROUGH FAILED: %d" % failures)
	AudioManager.quit_quietly(failures)

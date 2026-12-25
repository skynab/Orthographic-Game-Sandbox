extends Node
## Night camps: "Make camp" only after dark, stopped, with nothing else in
## reach; the camp (night light, a fire, the crew round it); one fireside story
## per crew member a night, in order, with their choices; sleeping until dawn
## (a new day, full health, Juno's overnight patch) and driving on from the
## same spot; a second night's stories; the way back surviving a reload; a
## camp alone; mud underfoot in the Reach. Run it like the playthroughs:
##
##   godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/camp.tscn
##
## It ends with "PLAYTHROUGH OK" (exit code 0) or "PLAYTHROUGH FAILED: n".

const OUTPOST := "res://scenes/world/hubs/outpost.tscn"
const OVERWORLD := "res://scenes/world/overworld/overworld.tscn"
const REACH := "res://scenes/world/overworld/reach.tscn"
const CAMP := NightCamp.SCENE
const OPEN_GRASS := Vector3(-150, 0, 30)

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


func _player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player


func _crawler() -> Crawler:
	return get_tree().get_first_node_in_group("crawler") as Crawler


func _arrive(path: String) -> Node:
	await _wait_until(func() -> bool: return not SceneLoader.is_traveling and _level() != null and _level().scene_file_path == path, 400)
	await _frames(8)
	var events := get_tree().get_first_node_in_group("road_events") as RoadEvents
	if events:
		events.distance_left = 1e9
	if _player():
		_player().is_invulnerable = true
	return _level()


func _talk(who: Node, picks: Array) -> PackedStringArray:
	var offered := PackedStringArray()
	_options = []
	await _wait_until(func() -> bool: return not Dialogue.is_ambient_playing(), 1200)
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
	await _frames(3)
	return offered


## Teleport the Crawler and let it settle.
func _park(at: Vector3) -> void:
	_crawler().arrive_at(Transform3D(Basis(), at))
	await _frames(6)


## Make camp from where the Crawler stands, as the prompt would.
func _make_camp() -> Node:
	await _frames(2)
	if _crawler().focused_interactable != _crawler().camp_spot:
		print("    (no Make camp prompt here)")
	_crawler().camp_spot.interact(_crawler())
	return await _arrive(CAMP)


func _run() -> void:
	await _frames(3)
	main.new_game()
	await _arrive(OUTPOST)
	for flag in ["heard_radio_intro", "gate_open", "hint_drive", "hint_stop", "hint_travel", "hint_camp"]:
		GameState.set_flag(StringName(flag))
	GameState.recruit(&"juno")
	GameState.recruit(&"sable")
	_level().get_node("ParkedCrawler")._on_interacted(_player())
	await _arrive(OVERWORLD)
	var crawler := _crawler()

	# --- When you can make camp ------------------------------------------------------------------
	await _park(OPEN_GRASS)
	GameState.clock_hours = 12.0
	await _frames(4)
	_check("not by day", not crawler.can_make_camp() and crawler.focused_interactable == null)
	GameState.clock_hours = 22.0
	await _frames(4)
	_check("after dark, stopped: Make camp for the night", crawler.can_make_camp() and crawler.focused_interactable == crawler.camp_spot
			and crawler.camp_spot.prompt == "Make camp for the night")
	Input.action_press("accelerate")
	await _frames(30)
	Input.action_release("accelerate")
	_check("not on the move", not crawler.can_make_camp() and crawler.focused_interactable != crawler.camp_spot)
	await _wait_until(func() -> bool: return crawler.speed() < 0.3, 600)
	var gate := _level().get_node("Stops/MarrowGate") as PointOfInterest
	await _park(gate.global_position + Vector3(0, 0, 2))
	_check("a stop in reach comes first", crawler.focused_interactable == gate.interactable)

	# --- The camp ----------------------------------------------------------------------------------
	await _park(OPEN_GRASS)
	var spot := crawler.global_position
	GameState.crawler_hull = GameState.crawler_max_hull * 0.4
	GameState.player_health = 2
	var camp := await _make_camp() as NightCamp
	_check("making camp takes you to the camp", camp != null and _level().scene_file_path == CAMP)
	if camp == null:
		_finish()
		return
	_check("night one", int(GameState.get_flag(&"camps_made", 0)) == 1)
	_check("it's night at camp: dark sky, a fire's light", (camp.get_node("WorldEnvironment") as WorldEnvironment).environment.background_color.v < 0.2
			and camp.fire_light.light_energy > 1.0 and camp.fire_light.omni_attenuation == 0.0)
	var energy_a := camp.fire_light.light_energy
	await _frames(7)
	_check("and the fire flickers", not is_equal_approx(energy_a, camp.fire_light.light_energy))
	_check("the fire crackles (its own sound bed)", camp.ambience == &"fire" and AudioManager.ambience.has(&"fire"))
	_check("the crew stand round the fire", camp.crew_at_fire().has(&"juno") and camp.crew_at_fire().has(&"sable"))
	var juno := camp.crew_npcs[&"juno"] as Npc
	_check("talking from camp.dlg", juno.dialogue_file == NightCamp.DIALOGUE and juno.start_title == "camp_juno")
	var to_fire: Vector3 = camp.get_node("Fire").global_position - juno.global_position
	to_fire.y = 0.0
	_check("facing the fire", absf(angle_difference(deg_to_rad(juno.facing_degrees), Player.yaw_of(to_fire.normalized()))) < 0.1)
	_check("the parked Crawler waits, and drives back to where you stopped", (camp.get_node("ParkedCrawler") as Node).get("use_return_point") == true
			and SceneLoader.return_point is Transform3D and (SceneLoader.return_point as Transform3D).origin.distance_to(spot) < 0.5)
	await _wait_until(func() -> bool: return Dialogue.is_ambient_playing(), 120)
	_check("someone gets the fire going", Dialogue.is_ambient_playing())
	await _wait_until(func() -> bool: return GameState.is_flag_set(&"camp_banter_juno_sable") or not Dialogue.is_ambient_playing(), 1200)
	_check("and Juno and Sable talk to each other", GameState.is_flag_set(&"camp_banter_juno_sable"))

	# --- Fireside stories ---------------------------------------------------------------------------
	var juno_before := GameState.get_affinity(&"juno")
	var offered := await _talk(juno, ["Tell me about her."])
	_check("Juno's first story: her mum", GameState.is_flag_set(&"camp_juno_1") and offered.size() > 0 and "Tell me about her." in offered[0], str(offered))
	_check("and how you answer counts", GameState.get_affinity(&"juno") == juno_before + 1)
	await _talk(juno, [])
	_check("one story a night", not GameState.is_flag_set(&"camp_juno_2"))
	var sable_before := GameState.get_affinity(&"sable")
	await _talk(camp.crew_npcs[&"sable"], ["You did the right thing."])
	_check("Sable's first: why she left Rook", GameState.is_flag_set(&"camp_sable_1") and GameState.get_affinity(&"sable") == sable_before + 1)

	# --- Sleep ------------------------------------------------------------------------------------
	var day := GameState.day
	var hull := GameState.crawler_hull
	var full_health := _player().health.max_health
	await _talk(camp.get_node("Bedroll"), ["Sleep until dawn."])
	await _arrive(OVERWORLD)
	_check("sleeping: dawn of the next day", GameState.day == day + 1 and is_equal_approx(GameState.clock_hours, NightCamp.DAWN), "day %d %s" % [GameState.day, DayCycle.clock_text()])
	_check("rested: full health", GameState.player_health < 0 or GameState.player_health >= full_health, "%d of %d" % [GameState.player_health, full_health])
	_check("Juno patched the hull overnight", is_equal_approx(GameState.crawler_hull, hull + GameState.crawler_max_hull * NightCamp.NIGHT_REPAIR))
	_check("and you drive on from where you stopped", _crawler().global_position.distance_to(spot) < 1.0)
	_check("in daylight", DayCycle.darkness() < 0.5 and not _crawler().can_make_camp())
	await _wait_until(func() -> bool: return Dialogue.is_ambient_playing(), 300)
	_check("with a word in the morning", Dialogue.is_ambient_playing())

	# --- A second night -----------------------------------------------------------------------------
	GameState.clock_hours = 23.0
	await _frames(4)
	camp = await _make_camp() as NightCamp
	_check("night two", int(GameState.get_flag(&"camps_made", 0)) == 2)
	offered = await _talk(camp.crew_npcs[&"juno"], ["Help you build a crawler of your own."])
	_check("Juno's second story: after the debt", GameState.is_flag_set(&"camp_juno_2") and GameState.is_flag_set(&"juno_dream"))
	offered = await _talk(camp.crew_npcs[&"sable"], ["I'll take first watch tonight."])
	_check("Sable's second: the first watch", GameState.is_flag_set(&"camp_sable_2") and GameState.is_flag_set(&"sable_watch"))

	# A reload at camp still knows the way back.
	SceneLoader.return_point = null
	SceneLoader.return_scene = ""
	SceneLoader.change_level_to_file(CAMP, "arrival")
	camp = await _arrive(CAMP) as NightCamp
	_check("a camp reloaded from a save knows the way back", SceneLoader.return_point is Transform3D and SceneLoader.return_scene == OVERWORLD
			and (SceneLoader.return_point as Transform3D).origin.distance_to(spot) < 0.5)
	camp.get_node("ParkedCrawler")._on_interacted(_player())
	await _arrive(OVERWORLD)
	_check("and drives you back to it (still night: you didn't sleep)", _crawler().global_position.distance_to(spot) < 1.0 and DayCycle.is_night())

	# --- Alone, and in the Reach ---------------------------------------------------------------------
	GameState.dismiss(&"juno")
	GameState.dismiss(&"sable")
	camp = await _make_camp() as NightCamp
	_check("alone, just you and the fire", camp.crew_at_fire().is_empty())
	camp.get_node("ParkedCrawler")._on_interacted(_player())
	await _arrive(OVERWORLD)
	SceneLoader.change_level_to_file(REACH, "causeway")
	await _arrive(REACH)
	await _park(Vector3(0, 0, -60))  # open mud, away from the stops
	GameState.clock_hours = 23.0
	await _frames(4)
	camp = await _make_camp() as NightCamp
	var albedo: Color = (camp.ground.material as ShaderMaterial).get_shader_parameter(&"albedo")
	_check("a camp in the Reach sits on mud", albedo.is_equal_approx(NightCamp.MUD))
	camp.get_node("ParkedCrawler")._on_interacted(_player())
	await _arrive(REACH)
	_check("and drives back to the Reach", _level().scene_file_path == REACH and _crawler().global_position.distance_to(Vector3(0, 0, -60)) < 1.0)
	_finish()


func _finish() -> void:
	print("PLAYTHROUGH OK" if failures == 0 else "PLAYTHROUGH FAILED: %d" % failures)
	AudioManager.quit_quietly(0 if failures == 0 else 1)

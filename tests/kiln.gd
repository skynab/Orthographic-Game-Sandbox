extends Node
## The Ashway, milestone 2 (docs/REGION_ASHWAY.md): Kiln, the hill town. Its
## stop on the Ashway; Tamsin and the dry well, the Tanker and the aqueduct;
## Bram's fuel, welding and bandages; Orrin hiding in the end kiln until
## Tamsin mentions him, and earning his trust (without spoiling the Spillway);
## freight to and from Kiln across three maps; and driving back out.
## Run it like the playthroughs:
##
##   godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/kiln.tscn
##
## It ends with "PLAYTHROUGH OK" (exit code 0) or "PLAYTHROUGH FAILED: n".

const OUTPOST := "res://scenes/world/hubs/outpost.tscn"
const DUSTWAY := "res://scenes/world/overworld/overworld.tscn"
const ASHWAY := "res://scenes/world/overworld/ashway.tscn"
const KILN := "res://scenes/world/hubs/kiln.tscn"

var failures := 0
var _options: PackedStringArray = []
var _lines: Array = []
@onready var main: Node = $Main


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	Dialogue.choices_started.connect(func(options: PackedStringArray) -> void: _options = options)
	Dialogue.line_started.connect(func(line: Dictionary) -> void: _lines.append(line))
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
	return _level()


## Talk to someone, picking choices by their first words. Returns the menus offered.
func _talk(who: Node, picks: Array) -> PackedStringArray:
	var offered := PackedStringArray()
	_options = []
	_lines.clear()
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
				Dialogue.abort()
				break
			Dialogue.choose(index)
		else:
			Dialogue.advance()
	await _frames(3)
	return offered


func _said(text: String) -> bool:
	return _lines.any(func(l: Dictionary) -> bool: return text in str(l.get("text", "")))


func _run() -> void:
	await _frames(3)
	main.new_game()
	await _arrive(OUTPOST)
	for flag in ["heard_radio_intro", "gate_open", "hint_drive", "hint_stop", "hint_travel", "hint_camp", "hint_move", "hint_pause", "hint_crew",
			"rook_paid", "heard_leaving_gate", "heard_pass_open", "heard_enter_ashway"]:
		GameState.set_flag(StringName(flag))
	GameState.give_scrap(200)
	_level().get_node("ParkedCrawler")._on_interacted(null)
	await _arrive(DUSTWAY)
	var pay_mg_lowmarket := Freight.pay_for(&"marrow_gate", &"lowmarket")
	_level().get_node("Stops/AshwayPass")._on_interacted(_crawler())
	var ashway := await _arrive(ASHWAY)

	# --- Kiln on the map -----------------------------------------------------------------------------
	var stop := ashway.get_node_or_null("Stops/Kiln") as PointOfInterest
	_check("Kiln is a stop on the Ashway, at the end of its road", stop != null and stop.visible and stop.display_name == "Kiln"
			and Terrain.sample_at(ashway.get_world_3d(), stop.global_position + Vector3(-6, 0, -1)) == &"road")
	_check("among brick houses", ashway.get_node("Landmarks").get_children().filter(func(c: Node) -> bool: return c.name.begins_with("KilnHouse")).size() >= 5)
	stop._on_interacted(_crawler())
	var kiln := await _arrive(KILN)
	_check("stopping there takes you into Kiln", kiln != null and kiln.scene_file_path == KILN)
	if kiln == null:
		_finish()
		return
	_check("with its own tune", kiln.get(&"music_track") == &"kiln" and AudioManager.current_track == &"kiln")
	await _wait_until(func() -> bool: return GameState.is_flag_set(&"heard_kiln_arrive"), 200)
	_check("and a word as you pull in", GameState.is_flag_set(&"heard_kiln_arrive"))

	# --- The people ----------------------------------------------------------------------------------
	var tamsin := kiln.get_node("Tamsin") as Npc
	var bram := kiln.get_node("Bram") as Npc
	var orrin := kiln.get_node("Orrin") as Npc
	_check("Tamsin, Bram and Orrin, with their own looks and voices", tamsin.character.id == &"tamsin" and bram.character.id == &"bram" and orrin.character.id == &"orrin"
			and Dialogue.character("tamsin") != null and Dialogue.character("bram") != null and Dialogue.character("orrin") != null)
	var arrival := _player().global_position
	_player().arrive_at(Transform3D(Basis(), orrin.global_position + Vector3(0, 0, 1.0)))
	await _frames(4)
	_check("Orrin's hiding: nobody's mentioned him yet, and there's no one to talk to", not orrin.visible and _player().focused_interactable == null)
	_player().arrive_at(Transform3D(Basis(), arrival))
	await _frames(2)

	var offered := await _talk(tamsin, ["Neither.", "Why is the well covered?", "Where does the water go?", "See you."])
	_check("Tamsin asks who you are", offered.size() > 0 and "Neither. Just a courier." in offered[0])
	_check("the well's been dry three summers", GameState.is_flag_set(&"kiln_well_known") and _said("Three summers"))
	_check("and the water goes down the highway in the Depot's tanker", GameState.is_flag_set(&"knows_tanker") and _said("tanker"))
	await _talk(kiln.get_node("WellSpot"), [])
	_check("the well: a tally of summers chalked on its lid", _said("tally"))
	await _talk(tamsin, ["Got any work?", "See you."])
	await _frames(3)
	_player().arrive_at(Transform3D(Basis(), orrin.global_position + Vector3(0, 0, 1.0)))
	await _frames(4)
	_check("asking for work points you to the man in the end kiln", GameState.is_flag_set(&"orrin_known") and orrin.visible and _player().focused_interactable == orrin.interactable)

	# Bram's shop.
	GameState.crawler_fuel = GameState.crawler_max_fuel * 0.5
	GameState.crawler_hull = GameState.crawler_max_hull * 0.5
	var scrap := GameState.scrap
	await _talk(bram, ["Fill her up", "Patch the hull", "That's all."])
	_check("Bram fills the tank", is_equal_approx(GameState.crawler_fuel, GameState.crawler_max_fuel) and GameState.scrap < scrap)
	_check("and welds the hull", is_equal_approx(GameState.crawler_hull, GameState.crawler_max_hull))
	GameState.player_medkits = 1
	scrap = GameState.scrap
	await _talk(bram, ["Med-kit", "That's all."])
	_check("and sells med-kits", GameState.player_medkits == 2 and GameState.scrap == scrap - 15)

	# Orrin.
	offered = await _talk(orrin, ["Tamsin says you know the Works.", "Why did you leave?", "I'm not Depot."])
	_check("Orrin, in Depot grey, kept the Works' valves", GameState.is_flag_set(&"orrin_met") and _said("valves"))
	_check("he hints at the Spillway without spoiling it", _said("For a fitting") and not _said("seal charge"))
	_check("telling him you're a courier with a debt earns his trust", GameState.is_flag_set(&"orrin_trusts") and GameState.get_affinity(&"orrin") == 1)
	await _talk(tamsin, ["Got any work?", "See you."])
	_check("and Tamsin says Kiln's ready when he is", _said("When he's ready"))
	GameState.set_flag(&"ending_towns")
	GameState.set_flag(&"orrin_trusts", false)
	await _talk(orrin, ["Tamsin says you know the Works.", "I'll come back."])
	_check("after the ending he knows what that fitting was", _said("seal charge"))
	GameState.set_flag(&"ending_towns", false)
	GameState.set_flag(&"orrin_trusts")

	# --- Freight -------------------------------------------------------------------------------------
	var board := kiln.get_node("FreightBoard") as FreightBoard
	_check("Kiln has a freight board", board.hub == &"kiln" and Freight.STOPS.has(&"kiln"))
	var places := Freight.destinations(&"kiln")
	_check("sending freight to the stops you've visited", places.has(&"marrow_gate") and not places.has(&"kiln"), str(places))
	_check("runs between maps go by the Dustway: Kiln to Lowmarket pays more than Kiln to Marrow Gate",
			Freight.pay_for(&"kiln", &"lowmarket") > Freight.pay_for(&"kiln", &"marrow_gate"))
	_check("and the Reach's prices haven't changed", Freight.pay_for(&"marrow_gate", &"lowmarket") == pay_mg_lowmarket
			and pay_mg_lowmarket == 5 + roundi((Vector2(-130, 58).distance_to(Vector2(176, -8)) + Vector2(-144, -2).distance_to(Vector2(-20, 46))) * 0.06))

	# --- Back out, and a delivery to Kiln ----------------------------------------------------------
	kiln.get_node("ParkedCrawler")._on_interacted(_player())
	ashway = await _arrive(ASHWAY)
	_check("the Crawler drives back out by Kiln", _crawler().global_position.distance_to((ashway.get_node("Stops/KilnExit") as Node3D).global_position) < 1.0)
	_check("and Kiln is somewhere you've been", GameState.is_flag_set(&"visited_kiln"))
	_check("so other boards can send freight there", Freight.destinations(&"marrow_gate").has(&"kiln"))
	var crate := Freight.make_offer(&"marrow_gate", &"kiln")
	GameState.cargo.append(crate)
	scrap = GameState.scrap
	_crawler().arrive_at(Transform3D(Basis(), (ashway.get_node("Stops/Kiln") as Node3D).global_position + Vector3(4, 0, 0)))
	await _frames(4)
	ashway.get_node("Stops/Kiln")._on_interacted(_crawler())
	await _arrive(KILN)
	_check("stopping at Kiln delivers a crate bound there", GameState.cargo.is_empty() and GameState.scrap == scrap + int(crate.pay), "%d scrap" % (GameState.scrap - scrap))
	_finish()


func _finish() -> void:
	print("PLAYTHROUGH OK" if failures == 0 else "PLAYTHROUGH FAILED: %d" % failures)
	AudioManager.quit_quietly(0 if failures == 0 else 1)

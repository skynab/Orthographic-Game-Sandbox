extends Node
## Day and night on the road: the clock and its curve, driving and fast travel
## moving it on, the maps' lighting, headlights and stop lamps, more ambushes
## after dark, Dispatch at dusk, the HUD and Status page, and saving. Run it
## like the playthroughs:
##
##   godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/day_night.tscn
##
## It ends with "PLAYTHROUGH OK" (exit code 0) or "PLAYTHROUGH FAILED: n".

const OUTPOST := "res://scenes/world/hubs/outpost.tscn"
const OVERWORLD := "res://scenes/world/overworld/overworld.tscn"
const REACH := "res://scenes/world/overworld/reach.tscn"

var failures := 0
@onready var main: Node = $Main


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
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


func _crawler() -> Crawler:
	return get_tree().get_first_node_in_group("crawler") as Crawler


func _arrive(path: String) -> Node:
	await _wait_until(func() -> bool: return not SceneLoader.is_traveling and _level() != null and _level().scene_file_path == path, 400)
	await _frames(8)
	return _level()


func _cycle() -> DayCycle:
	return get_tree().get_first_node_in_group("day_cycle") as DayCycle


func _run() -> void:
	await _frames(3)
	main.new_game()
	await _arrive(OUTPOST)
	for flag in ["heard_radio_intro", "gate_open", "hint_drive", "hint_stop", "hint_travel"]:
		GameState.set_flag(StringName(flag))

	# --- The clock -------------------------------------------------------------------------------------
	_check("a new game starts on day 1 at 08:00, in daylight", GameState.day == 1 and DayCycle.clock_text() == "08:00" and DayCycle.darkness() == 0.0)
	var curve_ok := DayCycle.darkness_at(12.0) == 0.0 and DayCycle.darkness_at(23.0) == 1.0 and DayCycle.darkness_at(3.0) == 1.0
	var dusk := DayCycle.darkness_at(19.5)
	var dawn := DayCycle.darkness_at(5.5)
	_check("dark at night, light by day, easing through dusk and dawn", curve_ok and dusk > 0.2 and dusk < 0.8 and dawn > 0.2 and dawn < 0.8, "dusk %.2f dawn %.2f" % [dusk, dawn])
	_check("phases are named", DayCycle.phase_name(12.0) == "Day" and DayCycle.phase_name(19.0) == "Dusk" and DayCycle.phase_name(1.0) == "Night" and DayCycle.phase_name(5.0) == "Dawn")
	GameState.clock_hours = 23.5
	DayCycle.advance(DayCycle.METRES_PER_HOUR)
	_check("driving past midnight starts a new day", GameState.day == 2 and DayCycle.clock_text() == "00:30", "day %d %s" % [GameState.day, DayCycle.clock_text()])
	GameState.clock_hours = 12.0
	GameState.day = 1

	# Zones keep their own light.
	var outpost_sun := _level().get_node("Sun") as DirectionalLight3D if _level().has_node("Sun") else null
	var outpost_energy := outpost_sun.light_energy if outpost_sun else -1.0
	GameState.clock_hours = 23.0
	await _frames(5)
	_check("hubs and zones keep their daytime light", outpost_sun == null or outpost_sun.light_energy == outpost_energy)
	GameState.clock_hours = 12.0

	# --- On the road -------------------------------------------------------------------------------------
	_level().get_node("ParkedCrawler")._on_interacted(null)
	await _arrive(OVERWORLD)
	var cycle := _cycle()
	var crawler := _crawler()
	_check("the road map runs a day cycle", cycle != null and cycle.sun != null and cycle.environment != null)
	var day_energy := cycle.sun.light_energy
	var day_ambient := cycle.environment.ambient_light_color
	_check("at noon the headlights are off", not crawler.headlights_on())
	var stop := _level().get_node("Stops/MarrowGate") as PointOfInterest
	_check("and the stops' lamps are out", not stop.lamp.visible)

	GameState.clock_hours = 23.0
	await _frames(3)
	_check("at night the sun is down to moonlight", cycle.sun.light_energy < day_energy * 0.4, "%.2f of %.2f" % [cycle.sun.light_energy, day_energy])
	_check("and the shadows go blue", cycle.environment.ambient_light_color.b > cycle.environment.ambient_light_color.r and cycle.environment.ambient_light_color != day_ambient)
	_check("the headlights come on", crawler.headlights_on())
	_check("and the stops light their lamps", stop.lamp.visible and stop.lamp.light_energy > 1.0)
	GameState.clock_hours = 19.25
	await _frames(3)
	_check("dusk is warm", cycle.sun.light_color.r > cycle.sun.light_color.b)

	# Driving moves the clock on; standing still doesn't.
	GameState.clock_hours = 10.0
	await _frames(30)
	_check("parked, the clock stands still", is_equal_approx(GameState.clock_hours, 10.0))
	var start := crawler.global_position
	Input.action_press("accelerate")
	await _frames(150)
	Input.action_release("accelerate")
	var driven := crawler.global_position.distance_to(start)
	var hours := GameState.clock_hours - 10.0
	_check("driving moves it on, an hour per 450 m", driven > 20.0 and absf(hours - driven / DayCycle.METRES_PER_HOUR) < 0.05, "%.0f m, %.3f h" % [driven, hours])
	await _wait_until(func() -> bool: return crawler.speed() < 0.5, 300)

	# Dispatch calls dusk once an evening.
	await _wait_until(func() -> bool: return not Dialogue.is_ambient_playing(), 1200)
	GameState.clock_hours = DayCycle.DUSK_HOUR - 0.001
	await _frames(2)
	crawler.velocity = Vector3(-sin(crawler.heading), 0.0, -cos(crawler.heading)) * 8.0
	await _wait_until(func() -> bool: return GameState.clock_hours >= DayCycle.DUSK_HOUR, 60)
	_check("crossing 19:00, Dispatch calls dusk", int(GameState.get_flag(&"dusk_called", 0)) == GameState.day and Dialogue.is_ambient_playing())
	await _wait_until(func() -> bool: return not Dialogue.is_ambient_playing(), 900)
	cycle._call_dusk()
	_check("once an evening", not Dialogue.is_ambient_playing())

	# More ambushes after dark.
	var events := get_tree().get_first_node_in_group("road_events") as RoadEvents
	GameState.recruit(&"sable")
	var counts := {}
	for h in [12.0, 23.0]:
		GameState.clock_hours = h
		events._rng.seed = 7  # the same rolls by day and by night, so it can't flake
		var ambushes := 0
		for i in 2000:
			if events._pick() == "ambush":
				ambushes += 1
		counts[h] = ambushes
	_check("raiders like the dark: more ambushes at night", counts[23.0] > counts[12.0] * 1.15, str(counts))

	# HUD and Status.
	GameState.clock_hours = 21.75
	GameState.day = 3
	var hud: Node = main.get_node("UI/HUD")
	_check("the HUD shows the day and time", hud.clock_text() == "Day 3  21:45  Night", hud.clock_text())
	var menu: Control = main.get_node("UI/PauseMenu")
	_check("so does the Status page", menu._status_page().contains("Day 3, 21:45 (night)"))

	# Fast travel takes time.
	GameState.set_flag(&"visited_rust_pit")
	GameState.clock_hours = 9.0
	GameState.refuel_crawler()
	var trips := FastTravel.destinations(get_tree())
	var rust: Dictionary = {}
	for trip in trips:
		if trip.name == "Rust Pit":
			rust = trip
	var expected: float = float(rust.get("distance", 0.0)) * FastTravel.ROAD_FACTOR / DayCycle.METRES_PER_HOUR
	FastTravel.go(rust)
	await _arrive(OVERWORLD)
	_check("fast travel moves the clock on by the drive", not rust.is_empty() and absf(GameState.clock_hours - 9.0 - expected) < 0.05, "+%.2f h of %.2f" % [GameState.clock_hours - 9.0, expected])

	# Saved.
	GameState.clock_hours = 2.5
	GameState.day = 4
	SaveManager.save_game(0)
	GameState.clock_hours = 12.0
	GameState.day = 1
	SaveManager.load_game(0)
	await _arrive(OVERWORLD)
	_check("the day and hour are saved", GameState.day == 4 and is_equal_approx(GameState.clock_hours, 2.5))
	_check("and a loaded map at 02:30 is dark", _crawler().headlights_on() and _cycle().sun.light_energy < day_energy * 0.4)

	# The Reach too.
	SceneLoader.change_level_to_file(REACH, "causeway")
	await _arrive(REACH)
	_check("the Reach has night too", _cycle() != null and _crawler().headlights_on())

	SaveManager.delete_save(0)
	print("PLAYTHROUGH OK" if failures == 0 else "PLAYTHROUGH FAILED: %d" % failures)
	AudioManager.quit_quietly(0 if failures == 0 else 1)

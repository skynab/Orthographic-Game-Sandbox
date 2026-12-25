extends Node
## The roof gun and road chases: fitting the gun (and Sable's perch) in the
## garage, the ambush offering a chase, raiders catching up and ramming, the
## gun's aim and hits, each way a chase can end, and the plow running raiders
## down. Run it like the playthroughs:
##
##   godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/road_chase.tscn
##
## It ends with "PLAYTHROUGH OK" (exit code 0) or "PLAYTHROUGH FAILED: n".

const OUTPOST := "res://scenes/world/hubs/outpost.tscn"
const OVERWORLD := "res://scenes/world/overworld/overworld.tscn"

var failures := 0
## How the last chase ended (RoadChase.finished).
var outcome := ""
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


func _crawler() -> Crawler:
	return get_tree().get_first_node_in_group("crawler") as Crawler


func _events() -> RoadEvents:
	return get_tree().get_first_node_in_group("road_events") as RoadEvents


func _level() -> Node:
	return SceneLoader.current_level


func _raiders() -> Array[Raider]:
	var out: Array[Raider] = []
	for node in get_tree().get_nodes_in_group("raider"):
		out.append(node as Raider)
	return out


func _arrive(path: String) -> Node:
	await _wait_until(func() -> bool: return not SceneLoader.is_traveling and _level() != null and _level().scene_file_path == path, 400)
	await _frames(8)
	return _level()


## Play the ambush road event, picking the option that starts with `pick`.
## Returns the options it offered.
func _ambush(pick: String) -> PackedStringArray:
	_options = []
	_events().trigger("ambush")
	var offered := PackedStringArray()
	var guard := 0
	while Dialogue.is_active and guard < 100:
		guard += 1
		if Dialogue._runner.is_waiting_for_choice():
			offered = _options.duplicate()
			var index := -1
			for i in _options.size():
				if _options[i].begins_with(pick):
					index = i
			if index < 0:
				Dialogue.abort()
				break
			Dialogue.choose(index)
		else:
			Dialogue.advance()
	await _frames(3)
	if _events().chase_active():
		outcome = ""
		_events().chase.finished.connect(func(result: String) -> void: outcome = result)
	return offered


## Shoot every raider off with the roof gun, aiming straight at each in turn.
func _shoot_all(gun: RoofGun, limit: int = 600) -> void:
	var n := 0
	while _events().chase_active() and n < limit:
		var target := gun.nearest_raider()
		if target and gun._cooldown <= 0.0:
			var to := target.global_position - gun.muzzle_position()
			to.y = 0.0
			gun.aim_direction = to.normalized()
			gun.fire()
		await _frames(1)
		n += 1


func _run() -> void:
	await _frames(3)
	main.new_game()
	await _arrive(OUTPOST)
	for flag in ["heard_radio_intro", "gate_open"]:
		GameState.set_flag(StringName(flag))
	GameState.recruit(&"juno")
	GameState.recruit(&"sable")
	SceneLoader.change_level_to_file(OVERWORLD, "marrow_gate")
	await _arrive(OVERWORLD)
	var crawler := _crawler()
	var events := _events()
	GameState.crawler_hull = GameState.crawler_max_hull

	# --- Without the gun ------------------------------------------------------------------------------
	var offered := await _ambush("Floor it.")
	_check("without the roof gun, an ambush offers no chase", not offered.is_empty() and not " ".join(offered).contains("roof gun"), str(offered))
	_check("and the gun isn't on the roof", not crawler.roof_gun.visible)
	GameState.crawler_hull = GameState.crawler_max_hull

	# --- The garage --------------------------------------------------------------------------------------
	var garage: Control = main.get_node("UI/Garage")
	garage.open()
	var arms := Database.BRANCHES.find("arms")
	var column: Array = garage.grid[arms] if arms >= 0 and arms < garage.grid.size() else []
	var ids: Array = column.map(func(u: UpgradeData) -> StringName: return u.id)
	_check("the garage has an ARMS column: the roof gun, then Sable's perch", ids == [&"roof_gun", &"sable_perch"], str(ids))
	GameState.dismiss(&"sable")
	_check("Sable's perch needs the gun and Sable aboard", GameState.upgrade_missing(&"sable_perch").size() == 2, str(GameState.upgrade_missing(&"sable_perch")))
	GameState.recruit(&"sable")
	GameState.give_scrap(400)
	garage.column = arms
	garage.row = 0
	var fitted: bool = garage.fit()
	garage.close()
	await _frames(3)
	_check("the roof gun fits, and shows on the cab roof", fitted and GameState.upgrade_level(&"roof_gun") == 1 and crawler.roof_gun.visible)

	# --- A chase starts ------------------------------------------------------------------------------------
	offered = await _ambush("Man the roof gun.")
	_check("with the gun, the ambush offers a chase", " ".join(offered).contains("Man the roof gun."), str(offered))
	_check("picking it starts a chase: three raiders, the gun manned", events.chase_active() and _raiders().size() == 3 and crawler.roof_gun.active, "%d raiders" % _raiders().size())
	var spawn_far := true
	for raider in _raiders():
		spawn_far = spawn_far and raider.global_position.distance_to(crawler.global_position) > 12.0
	_check("they come from behind, off the Crawler", spawn_far)
	await _frames(2)
	_check("the first chase shows the roof gun's controls", main.get_node("UI/Hints").current == &"gun")
	_check("no ambush trip is left pending", not GameState.is_flag_set(&"ambush_pending") and not SceneLoader.is_traveling)

	# No other road events roll during a chase.
	events.distance_left = 0.1
	crawler.velocity = Vector3(-sin(crawler.heading), 0.0, -cos(crawler.heading)) * 12.0
	await _frames(6)
	_check("no other road event rolls during a chase", not Dialogue.is_active and events.distance_left == 0.1)

	# They catch up and ram a parked Crawler.
	var hull := GameState.crawler_hull
	var close_in := await _wait_until(func() -> bool:
		for raider in _raiders():
			if raider.mode == Raider.Mode.FLANK:
				return true
		return false, 900)
	_check("raiders catch up and run alongside", close_in < 900, "%d frames" % close_in)
	var winds := await _wait_until(func() -> bool:
		for raider in _raiders():
			if raider.mode == Raider.Mode.WIND_UP:
				return true
		return false, 600)
	_check("one winds up (lamp flashing) before it swerves in", winds < 600)
	await _wait_until(func() -> bool: return GameState.crawler_hull < hull, 600)
	_check("a ram costs hull", GameState.crawler_hull < hull, "%.0f -> %.0f" % [hull, GameState.crawler_hull])

	# Aim: a gamepad with the stick at rest swings to the nearest raider.
	InputMode.using_gamepad = true
	var gun := crawler.roof_gun
	# The gun swings smoothly and the raiders keep moving: give it a moment to settle.
	var on_target := func() -> bool:
		var target := gun.nearest_raider()
		if target == null:
			return false
		var to_target := target.global_position - gun.muzzle_position()
		to_target.y = 0.0
		return gun.aim_direction.dot(to_target.normalized()) > 0.98
	await _wait_until(on_target, 30)
	_check("on a gamepad the gun swings to the nearest raider", on_target.call())
	InputMode.using_gamepad = false
	var nearest := gun.nearest_raider()
	var to_nearest := nearest.global_position - gun.muzzle_position() if nearest else Vector3.FORWARD
	to_nearest.y = 0.0

	# A miss is a miss.
	var away := -to_nearest.normalized()
	var sideways := Vector3(away.z, 0.0, -away.x)
	var miss_aim := away
	for raider in _raiders():
		var to := raider.global_position - gun.muzzle_position()
		to.y = 0.0
		if to.normalized().dot(miss_aim) > 0.9:
			miss_aim = sideways
	gun.aim_direction = miss_aim
	_check("a bolt aimed at nothing hits nothing", gun.fire() == null)

	# Shoot them all off.
	var scrap := GameState.scrap
	await _shoot_all(gun)
	_check("shooting every raider off wins the chase", outcome == "won", outcome)
	_check("their stash and a bounty each: 25 + 3 x 5 scrap", GameState.scrap - scrap == 40, "+%d" % (GameState.scrap - scrap))
	_check("and the gun stands down", not gun.active)
	await _frames(150)
	_check("wrecks clear away", get_tree().get_nodes_in_group("raider").is_empty() and _level().find_children("*", "Raider", true, false).is_empty())

	# --- Sable's perch and outrunning them --------------------------------------------------------------
	garage.open()
	garage.column = arms
	garage.row = 1
	_check("Sable's perch fits with her aboard", garage.fit())
	garage.close()
	await _frames(3)
	GameState.crawler_hull = GameState.crawler_max_hull
	await _ambush("Man the roof gun.")
	await _frames(int(RoadChase.SABLE_INTERVAL * 60) + 30)
	var hurt := 0
	for raider in _raiders():
		if raider.health < 5:
			hurt += 1
	_check("Sable picks raiders off from her perch", hurt > 0 or events.chase.wrecked > 0)
	scrap = GameState.scrap
	var far := _farthest_stop()
	crawler.arrive_at(far.global_transform)
	var lost := await _wait_until(func() -> bool: return not events.chase_active(), 400)
	_check("outrunning them loses them, no stash", lost < 400 and outcome == "lost" and GameState.scrap - scrap < RoadChase.STASH, "%s +%d" % [outcome, GameState.scrap - scrap])
	await _frames(300)
	_check("and the rest drive off", get_tree().get_nodes_in_group("raider").is_empty())

	# --- Stripped -------------------------------------------------------------------------------------------
	GameState.dismiss(&"sable")
	await _ambush("Man the roof gun.")
	scrap = GameState.scrap
	GameState.crawler_hull = 0.0
	await _wait_until(func() -> bool: return not events.chase_active(), 60)
	_check("a wrecked hull: the raiders strip 15 scrap and go", outcome == "stripped" and scrap - GameState.scrap == RoadChase.HULL_TOLL, "%s -%d" % [outcome, scrap - GameState.scrap])
	GameState.crawler_hull = GameState.crawler_max_hull
	await _frames(300)

	# --- The Crawler's nose -------------------------------------------------------------------------------
	await _ambush("Man the roof gun.")
	var victim: Raider = _raiders()[0]
	var forward := Vector3(-sin(crawler.heading), 0.0, -cos(crawler.heading))
	crawler.forward_speed = 15.0
	victim.global_position = crawler.global_position + forward * 2.0
	victim._contact_cooldown = 0.0
	victim._check_contact()
	_check("running a raider down with the nose hurts it", victim.health == 3 and not victim.is_wrecked, "health %d" % victim.health)
	GameState.upgrades[&"plow"] = 1
	var second: Raider = _raiders()[1]
	crawler.forward_speed = 15.0
	second.global_position = crawler.global_position + forward * 2.0
	second._contact_cooldown = 0.0
	hull = GameState.crawler_hull
	second._check_contact()
	_check("with the ram plow it's wrecked outright, at no cost to the hull", second.is_wrecked and GameState.crawler_hull == hull)

	GameState.crawler_hull = 50.0
	await _frames(150)
	_check("Juno doesn't patch the hull mid-chase", GameState.crawler_hull <= 50.0 and events.chase_active(), "%.0f" % GameState.crawler_hull)

	# The gun's binding is in the controls list, and every row of it can be reached on screen.
	var options: Control = main.get_node("UI/OptionsMenu")
	options.open()
	options._show_page(&"controls")
	options._menu.select(options._items.size() - 1)
	await _frames(3)
	var last: Button = options._menu.button_at(options._items.size() - 1)
	_check("the controls page lists the roof gun, and scrolls to its last row", options._items.has(&"vehicle_fire") and last.get_global_rect().end.y <= 340.0, "%.0f" % last.get_global_rect().end.y)
	options.close()
	await _frames(2)

	# Leaving mid-chase: nothing follows you.
	SceneLoader.change_level_to_file(OUTPOST, "north_road")
	await _arrive(OUTPOST)
	_check("leaving the map mid-chase leaves the raiders behind", get_tree().get_nodes_in_group("raider").is_empty())

	print("PLAYTHROUGH OK" if failures == 0 else "PLAYTHROUGH FAILED: %d" % failures)
	AudioManager.quit_quietly(0 if failures == 0 else 1)


func _farthest_stop() -> Node3D:
	var best: Node3D = null
	var best_distance := 0.0
	for stop in _level().get_node("Stops").get_children():
		var spot := stop as Node3D
		var distance := spot.global_position.distance_to(_crawler().global_position)
		if distance > best_distance:
			best = spot
			best_distance = distance
	return best

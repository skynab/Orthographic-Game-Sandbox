extends Node
## The winch: the garage's RIG column, the two river crossings on the Dustway,
## hauling across both ways, the post without a winch, no hauling (or pausing)
## mid-chase or mid-river, and the map. Run it like the playthroughs:
##
##   godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/winch.tscn
##
## It ends with "PLAYTHROUGH OK" (exit code 0) or "PLAYTHROUGH FAILED: n".

const OUTPOST := "res://scenes/world/hubs/outpost.tscn"
const OVERWORLD := "res://scenes/world/overworld/overworld.tscn"
## The river's banks on the Dustway (its walls fill x 15 to 25).
const RIVER_WEST := 15.0
const RIVER_EAST := 25.0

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


## Park the Crawler at `crossing`'s landing on `side`, facing the river.
func _park(crossing: WinchCrossing, side: int) -> void:
	var at := crossing.landing(side)
	var facing := (crossing.landing(-side) - at).normalized()
	_crawler().arrive_at(Transform3D(Basis(Vector3.UP, Player.yaw_of(facing)), at))
	await _frames(10)


func _run() -> void:
	await _frames(3)
	main.new_game()
	await _arrive(OUTPOST)
	for flag in ["heard_radio_intro", "gate_open", "hint_drive", "hint_stop", "hint_travel"]:
		GameState.set_flag(StringName(flag))

	# --- The garage ------------------------------------------------------------------------------------
	var garage: Control = main.get_node("UI/Garage")
	garage.open()
	var rig := Database.BRANCHES.find("rig")
	var column: Array = garage.grid[rig] if rig >= 0 and rig < garage.grid.size() else []
	_check("the garage has a RIG column with the winch", column.size() == 1 and (column[0] as UpgradeData).id == &"winch")
	var last_box: Rect2 = garage._box_rect(garage.grid.size() - 1, 0)
	_check("six columns fit the panel", garage.grid.size() == 6 and last_box.end.x <= garage.PANEL.end.x - 8.0, "%.0f" % last_box.end.x)
	var widest := ""
	var widest_px := 0.0
	for upgrade in Database.upgrade_list():
		var px: float = garage._font.get_string_size(upgrade.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		if px > widest_px:
			widest_px = px
			widest = upgrade.display_name
	_check("every upgrade's name fits its box", widest_px <= garage.BOX_SIZE.x - 10.0, "%s %.0f px" % [widest, widest_px])
	garage.close()
	await _frames(3)

	# --- The crossings -------------------------------------------------------------------------------------
	_level().get_node("ParkedCrawler")._on_interacted(null)
	await _arrive(OVERWORLD)
	var crossings: Array[WinchCrossing] = []
	for node in get_tree().get_nodes_in_group("winch_crossing"):
		crossings.append(node as WinchCrossing)
	var banks_ok := crossings.size() == 2
	for crossing in crossings:
		banks_ok = banks_ok and crossing.landing(-1).x < RIVER_WEST - 2.0 and crossing.landing(1).x > RIVER_EAST + 2.0
	_check("two winch crossings, landings clear of both banks", banks_ok)
	var south: WinchCrossing = _level().get_node("WinchCrossings/WinchSouth")
	var bridge_z := -25.0
	var test_track := Vector2(-40, 92)
	var spillway := Vector2(104, 101)
	var by_bridge := test_track.distance_to(Vector2(20, bridge_z)) + Vector2(20, bridge_z).distance_to(spillway)
	var by_winch := test_track.distance_to(Vector2(20, 72)) + Vector2(20, 72).distance_to(spillway)
	_check("the south winch is a real shortcut (Test Track to the Spillway)", by_winch < by_bridge * 0.7, "%.0f m vs %.0f m" % [by_winch, by_bridge])

	# Without a winch.
	await _park(south, -1)
	var spot: Interactable = south.landings[0]
	_check("without a winch the post says what it needs", spot.prompt.contains("needs a winch"))
	spot.interact(_crawler())
	await _frames(10)
	_check("and nothing happens", not south.hauling and not _crawler().is_hauled)

	# With one.
	GameState.give_scrap(200)
	GameState.buy_upgrade(&"winch")
	await _frames(2)
	_check("with it: \"Winch across\"", spot.prompt == "Winch across")
	await _park(south, -1)
	_check("the Crawler can stop at the landing and use it", _crawler().focused_interactable == spot, str(_crawler().focused_interactable))
	spot.interact(_crawler())
	await _frames(20)
	var menu: Control = main.get_node("UI/PauseMenu")
	_check("hauling: no driving, no collisions, no pausing mid-river", south.hauling and _crawler().is_hauled and _crawler().get_node("CollisionShape3D").disabled and not menu._can_open())
	_check("and no prompt hanging over the post", _crawler().focused_interactable == null)
	var frames := await _wait_until(func() -> bool: return not south.hauling, 600)
	var east := south.landing(1)
	var at := _crawler().global_position
	_check("it hauls across to the east landing", frames < 600 and Vector2(at.x, at.z).distance_to(Vector2(east.x, east.z)) < 0.5, "%s in %d frames" % [at.snapped(Vector3.ONE * 0.1), frames])
	await _frames(5)
	_check("and hands back control", not _crawler().is_hauled and not _crawler().get_node("CollisionShape3D").disabled and _crawler().is_physics_processing() and menu._can_open())
	var before := _crawler().global_position
	Input.action_press("accelerate")
	await _frames(90)
	Input.action_release("accelerate")
	_check("it drives off on the far bank", _crawler().global_position.distance_to(before) > 5.0 and _crawler().global_position.x > RIVER_EAST, "%.1f m" % _crawler().global_position.distance_to(before))
	await _wait_until(func() -> bool: return _crawler().speed() < 0.5, 300)

	# And back.
	await _park(south, 1)
	south.landings[1].interact(_crawler())
	await _wait_until(func() -> bool: return not south.hauling, 600)
	await _frames(3)
	_check("and back again, east to west", _crawler().global_position.x < RIVER_WEST - 2.0 and not _crawler().is_hauled)

	# The north crossing works too.
	var north: WinchCrossing = _level().get_node("WinchCrossings/WinchNorth")
	await _park(north, -1)
	north.landings[0].interact(_crawler())
	await _wait_until(func() -> bool: return not north.hauling, 600)
	await _frames(3)
	_check("the north crossing hauls across", _crawler().global_position.x > RIVER_EAST + 2.0)

	# Not with raiders on your tail.
	GameState.buy_upgrade(&"roof_gun")
	var events := get_tree().get_first_node_in_group("road_events") as RoadEvents
	await _park(north, 1)
	events.start_chase()
	north.landings[1].interact(_crawler())
	await _frames(5)
	_check("no winching mid-chase", events.chase_active() and not north.hauling and not _crawler().is_hauled)
	events.chase._finish("timeout")
	await _frames(5)

	# The map.
	menu.open()
	menu._menu.select(menu.PAGES.find("Map"))
	await _frames(3)
	var map_view: Control = menu._map
	_check("the map shows both winch crossings", (map_view._data.get("winches", []) as Array).size() == 2)
	menu.close()
	await _frames(3)

	print("PLAYTHROUGH OK" if failures == 0 else "PLAYTHROUGH FAILED: %d" % failures)
	AudioManager.quit_quietly(0 if failures == 0 else 1)

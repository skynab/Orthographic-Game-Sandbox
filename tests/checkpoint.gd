extends Node
## The Ashway, milestone 3 (docs/REGION_ASHWAY.md): Depot checkpoints stand
## where ambushes would, and searchlights at night. Each checkpoint choice:
## paying, Sable's bluff (only if she trusts you), ramming it (only with the
## plow), turning back, and running it with the barrier down (hull, and a
## patrol). Depot patrols in grey with no roof gun reticle when none is
## fitted. The searchlights: dark by day, sweeping the road at night, a patrol
## when they catch you, then a rest. The Dustway keeps its ambushes.
## Run it like the playthroughs:
##
##   godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/checkpoint.tscn
##
## It ends with "PLAYTHROUGH OK" (exit code 0) or "PLAYTHROUGH FAILED: n".

const OUTPOST := "res://scenes/world/hubs/outpost.tscn"
const DUSTWAY := "res://scenes/world/overworld/overworld.tscn"
const ASHWAY := "res://scenes/world/overworld/ashway.tscn"
## A straight stretch of the highway (leg 1), heading along it.
const ROAD_START := Vector3(-4, 0, 68.6)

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


func _crawler() -> Crawler:
	return get_tree().get_first_node_in_group("crawler") as Crawler


func _events() -> RoadEvents:
	return get_tree().get_first_node_in_group("road_events") as RoadEvents


func _arrive(path: String) -> Node:
	await _wait_until(func() -> bool: return not SceneLoader.is_traveling and _level() != null and _level().scene_file_path == path, 400)
	await _frames(8)
	if _events():
		_events().distance_left = 1e9
	return _level()


## Put the Crawler on the straight stretch, heading up it, stopped.
func _on_highway() -> void:
	var leg_yaw := Player.yaw_of(Vector3(50, 0, -12).normalized())
	_crawler().arrive_at(Transform3D(Basis(Vector3.UP, leg_yaw), ROAD_START))
	await _frames(4)


## Stage a checkpoint and run its conversation, picking `pick` (by its first
## words). Returns the choices offered.
func _checkpoint(pick: String) -> PackedStringArray:
	_options = []
	await _wait_until(func() -> bool: return not Dialogue.is_ambient_playing(), 1200)
	_events().trigger("checkpoint")
	var offered := PackedStringArray()
	var guard := 0
	while Dialogue.is_active and guard < 200:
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
	await _frames(4)
	return offered


func _roadside() -> Roadside:
	return _events().roadside if _events().roadside and is_instance_valid(_events().roadside) else null


## Drive on through the checkpoint.
func _drive_through() -> void:
	Input.action_press("accelerate")
	await _frames(110)
	Input.action_release("accelerate")
	await _frames(4)


func _end_chase() -> void:
	if _events().chase_active():
		_events().chase._finish("lost")
	await _frames(3)


func _run() -> void:
	await _frames(3)
	main.new_game()
	await _arrive(OUTPOST)
	for flag in ["heard_radio_intro", "gate_open", "hint_drive", "hint_stop", "hint_travel", "hint_camp", "rook_paid",
			"heard_leaving_gate", "heard_pass_open", "heard_enter_ashway", "heard_lookout"]:
		GameState.set_flag(StringName(flag))
	GameState.recruit(&"sable")
	GameState.give_scrap(100)
	_level().get_node("ParkedCrawler")._on_interacted(null)
	await _arrive(DUSTWAY)
	var dust_picks := PackedStringArray()
	for i in 200:
		dust_picks.append(_events()._pick())
	_check("the Dustway still has its ambushes", "ambush" in dust_picks and not "checkpoint" in dust_picks)
	_level().get_node("Stops/AshwayPass")._on_interacted(_crawler())
	await _arrive(ASHWAY)

	# --- Checkpoints in place of ambushes ------------------------------------------------------------
	var picks := PackedStringArray()
	for i in 200:
		picks.append(_events()._pick())
	_check("on the Ashway, Depot checkpoints come up where ambushes would", "checkpoint" in picks and not "ambush" in picks)
	_check("and its chases are Depot patrols", _events().chase_livery == "depot")

	# Pay.
	await _on_highway()
	var scrap := GameState.scrap
	var offered := await _checkpoint("Pay the toll")
	var scene := _roadside()
	_check("a barrier across the highway, a hut and two guards in Depot grey", scene != null and scene.kind == "checkpoint" and scene.people.size() == 2
			and scene.people.all(func(p: Humanoid) -> bool: return p.coat_color.is_equal_approx(Roadside.DEPOT_COAT)))
	_check("the choices: pay or turn back (no bluff, no ram yet)", offered.size() == 2 and offered[0].begins_with("Pay the toll") and offered[1] == "Turn back.", str(offered))
	_check("paying: twenty scrap and the barrier lifts", GameState.scrap == scrap - 20 and scene.boom_up)
	var hull := GameState.crawler_hull
	await _drive_through()
	_check("and you drive on, no harm, nobody after you", is_equal_approx(GameState.crawler_hull, hull) and not _events().chase_active() and not scene.boom_broken)

	# Sable's bluff.
	GameState.add_affinity(&"sable", 3)
	await _on_highway()
	scrap = GameState.scrap
	var sable_before := GameState.get_affinity(&"sable")
	offered = await _checkpoint("Sable, talk us through.")
	_check("with Sable trusting you, she can bluff you through", "Sable, talk us through." in offered and _roadside().boom_up and GameState.scrap == scrap,
			"offered %s, up %s, scrap %d -> %d" % [offered, _roadside().boom_up, scrap, GameState.scrap])
	_check("and she enjoys it", GameState.get_affinity(&"sable") == sable_before + 1)

	# Ram it (the plow).
	GameState.upgrades[&"plow"] = 1
	await _on_highway()
	hull = GameState.crawler_hull
	offered = await _checkpoint("Ram it.")
	_check("with the plow fitted, you can ram it", "Ram it." in offered and not _roadside().boom_up)
	await _drive_through()
	_check("the barrier snaps under the plow, no hull lost", _roadside() == null or _roadside().boom_broken)
	_check("and a Depot patrol comes after you", _events().chase_active() and _events().chase.livery == "depot", str(_events().chase_active()))
	if _events().chase_active():
		var buggy: Raider = _events().chase.raiders[0]
		_check("two buggies in Depot grey with blue pennants", _events().chase.raiders.size() == 2 and buggy._paint(0).is_equal_approx(Raider.LIVERIES["depot"][0]))
		_check("no roof gun reticle without the roof gun fitted", not _crawler().roof_gun.active)
	_check("no hull lost to the ram", is_equal_approx(GameState.crawler_hull, hull))
	await _end_chase()
	GameState.upgrades.erase(&"plow")

	# Turn back, then run it anyway.
	await _on_highway()
	var heading := _crawler().heading
	await _checkpoint("Turn back.")
	_check("turning back faces you back down the road", absf(angle_difference(_crawler().heading, heading)) > PI * 0.9)
	var barrier := _roadside()
	hull = GameState.crawler_hull
	_crawler().turn_around()
	await _drive_through()
	_check("drive through it down and it snaps", barrier != null and barrier.boom_broken)
	_check("costing hull without the plow", GameState.crawler_hull < hull, "%.0f -> %.0f" % [hull, GameState.crawler_hull])
	_check("and the patrol gives chase", _events().chase_active() and int(GameState.get_flag(&"checkpoint_run", 0)) == 2)
	await _end_chase()

	# --- Searchlights ------------------------------------------------------------------------------
	var lights := get_tree().get_nodes_in_group("searchlight")
	_check("five Depot searchlights along the highway", lights.size() == 5)
	var light := lights[0] as SearchlightPost
	GameState.clock_hours = 12.0
	await _frames(3)
	_check("dark by day", not light.is_lit() and not light.get_node("Head/Lamp/Light").visible)
	GameState.clock_hours = 23.0
	await _frames(3)
	_check("lit at night", light.is_lit() and light.get_node("Head/Lamp/Light").visible and light.get_node("Head/Lamp/Beam").visible)
	var on_road := 0
	var swept := 0.0
	var first_point := light.beam_point()
	for i in 720:  # a whole sweep, there and back
		await _frames(1)
		var point := light.beam_point()
		swept = maxf(swept, point.distance_to(first_point))
		if Terrain.sample_at(_level().get_world_3d(), point) == &"road":
			on_road += 1
	_check("its beam sweeps along the highway", on_road > 500 and swept > 8.0, "%d of 720 frames on the road, %.1f m of sweep" % [on_road, swept])
	_crawler().arrive_at(Transform3D(Basis(), Vector3(-130, 0, 70)))  # well away from every beam
	await _frames(3)
	var point := light.beam_point()
	_crawler().arrive_at(Transform3D(Basis(), Vector3(point.x, 0, point.z)))
	await _wait_until(func() -> bool: return light.spotted_count > 0, 60)
	_check("caught in the light: spotted, and a patrol comes", light.spotted_count == 1 and _events().chase_active())
	await _end_chase()
	for i in 60:
		point = light.beam_point()
		_crawler().arrive_at(Transform3D(Basis(), Vector3(point.x, 0, point.z)))
		await _frames(1)
	_check("then the post rests before it can spot you again", light.spotted_count == 1 and not _events().chase_active())
	GameState.clock_hours = 12.0
	_finish()


func _finish() -> void:
	print("PLAYTHROUGH OK" if failures == 0 else "PLAYTHROUGH FAILED: %d" % failures)
	AudioManager.quit_quietly(0 if failures == 0 else 1)

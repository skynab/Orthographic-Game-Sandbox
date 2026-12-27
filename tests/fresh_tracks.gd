extends Node
## Tobin's side job, "Fresh Tracks": the Wreckers' trail from his robbed cart,
## the fork and the decoy, the hidden camp turning up on the map as you near
## it, the fight there, his crates and the spotlight, and paying out at Marrow
## Gate. Also: raider buggies leave pale tracks in a road chase. The courier is
## made invulnerable and the fight is won by force, so this checks the wiring.
## Run it like the playthroughs:
##
##   godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/fresh_tracks.tscn
##
## It ends with "PLAYTHROUGH OK" (exit code 0) or "PLAYTHROUGH FAILED: n".

const OUTPOST := "res://scenes/world/hubs/outpost.tscn"
const OVERWORLD := "res://scenes/world/overworld/overworld.tscn"
const CAMP := "res://scenes/world/zones/wrecker_camp.tscn"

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


## The job's current line in the journal.
func _stage_text() -> String:
	var stage := GameState.quest_stage(&"fresh_tracks")
	var data := Database.quest(&"fresh_tracks")
	return data.stages[stage] if data and stage >= 0 and stage < data.stages.size() else ""


func _arrive(path: String) -> Node:
	await _wait_until(func() -> bool: return not SceneLoader.is_traveling and _level() != null and _level().scene_file_path == path, 400)
	await _frames(8)
	var player := _player()
	if player:
		player.is_invulnerable = true
	var events := get_tree().get_first_node_in_group("road_events") as RoadEvents
	if events:
		events.distance_left = 1e9  # no road events while we drive about
	return _level()


## Talk to someone (an Npc, a TalkSpot or a stop), picking choices by their first words.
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


func _stop_at(stop: String, path: String) -> Node:
	_level().get_node("Stops/" + stop)._on_interacted(_crawler())
	return await _arrive(path)


func _drive_off() -> Node:
	_level().get_node("ParkedCrawler")._on_interacted(_player())
	return await _arrive(OVERWORLD)


func _win(done: Callable, limit: int = 2400) -> void:
	var n := 0
	while not done.call() and n < limit:
		for node in get_tree().get_nodes_in_group("enemy"):
			var enemy := node as Enemy
			if enemy and enemy.is_inside_tree() and not enemy.health.is_dead() and not enemy.is_invulnerable:
				enemy.health.take_damage(DamageInfo.create(99, Vector3.ZERO, null))
		await _frames(1)
		n += 1


func _teleport(at: Vector3, yaw_degrees: float = 0.0) -> void:
	_crawler().arrive_at(Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_degrees)), at))
	await _frames(4)


func _is_stop_on_map(stop_name: String) -> bool:
	var stop := _level().get_node_or_null("Stops/" + stop_name) as PointOfInterest
	return stop != null and stop.is_in_group("poi") and stop.visible


## Something solid standing within `radius` of `at` (props, rocks, walls).
## Rays straight down, at the point and four around it: a solid's top is hit
## wherever the ray lands (a shape query misses a sphere wholly inside a thick
## obstacle, because level geometry is hollow).
func _solid_at(at: Vector3, radius: float) -> bool:
	var space: PhysicsDirectSpaceState3D = _level().get_world_3d().direct_space_state
	for offset: Vector3 in [Vector3.ZERO, Vector3(radius, 0, 0), Vector3(-radius, 0, 0), Vector3(0, 0, radius), Vector3(0, 0, -radius)]:
		var from: Vector3 = Vector3(at.x, 12.0, at.z) + offset
		var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 12.0, Layers.WORLD)
		var crawler := _crawler()
		if crawler:
			ray.exclude = [crawler.get_rid()]
		var hit: Dictionary = space.intersect_ray(ray)
		if not hit.is_empty() and (hit.position as Vector3).y > 0.3:
			return true
	return false


func _run() -> void:
	await _frames(3)
	main.new_game()
	await _arrive(OUTPOST)
	for flag in ["heard_radio_intro", "gate_open", "hint_drive", "hint_stop", "hint_travel"]:
		GameState.set_flag(StringName(flag))

	# --- Before the job ----------------------------------------------------------------------------
	await _drive_off()
	var loaded := _level().get_node("RaiderTrails/Loaded") as RaiderTrail
	var decoy := _level().get_node("RaiderTrails/Decoy") as RaiderTrail
	var camp_decor := _level().get_node("Landmarks/WreckerCamp") as Node3D
	var tent_at := (camp_decor.get_node("TentBig") as Node3D).global_position
	_check("before the job: no trail on the road", loaded.marks == null and decoy.marks == null)
	_check("no cart and no camp on the map", not _is_stop_on_map("TobinsCart") and not _is_stop_on_map("WreckerCamp"))
	_check("and no camp in the rocks, not even to bump into", not camp_decor.visible and not _solid_at(tent_at, 0.6))

	# --- Tobin asks ----------------------------------------------------------------------------------
	await _stop_at("MarrowGate", OUTPOST)
	var offered := await _talk(_level().get_node("Tobin"), ["You look worried.", "I'll follow the tracks."])
	_check("Tobin's worried once the gate's open", offered.size() > 0 and "You look worried." in offered[0], str(offered))
	_check("he asks you to follow the Wreckers' tracks", GameState.quest_stage(&"fresh_tracks") == 0 and GameState.is_flag_set(&"trail_active"))
	_check("the journal says where his cart is", "east of the junction" in _stage_text())

	# --- The trail ------------------------------------------------------------------------------------
	await _drive_off()
	loaded = _level().get_node("RaiderTrails/Loaded") as RaiderTrail
	decoy = _level().get_node("RaiderTrails/Decoy") as RaiderTrail
	camp_decor = _level().get_node("Landmarks/WreckerCamp") as Node3D
	_check("now pale Wrecker tracks lead off from the cart", loaded.marks != null and loaded.marks.visible and loaded.marks.mark_count() > 200, "%d marks" % (loaded.marks.mark_count() if loaded.marks else 0))
	_check("and a second, lighter set: the decoy", decoy.marks != null and decoy.marks.visible and decoy.marks.mark_count() > 60)
	if loaded.marks == null or decoy.marks == null:
		_finish()
		return
	_check("they're the Wreckers' pale colour, not the Crawler's red", loaded.marks.color == TreadMarks.RAIDER_COLOR and loaded.marks.color != TreadMarks.CRAWLER_COLOR)
	_check("the loaded buggy's tracks are wider than the decoy's", loaded.tread_width > decoy.tread_width * 1.3)
	_check("and they don't fade", loaded.marks.lifetime > 1e6)
	var cart := _level().get_node("Stops/TobinsCart") as PointOfInterest
	var camp_stop := _level().get_node("Stops/WreckerCamp") as PointOfInterest
	var line := loaded.path()
	_check("the trail starts at Tobin's cart", line[0].distance_to(cart.global_position) < 4.0, "%.1f m" % line[0].distance_to(cart.global_position))
	var buggy := camp_decor.get_node("LoadedBuggy") as Node3D
	var trail_end := line[line.size() - 1]
	_check("and ends at the loaded buggy in the camp", Vector2(trail_end.x - buggy.global_position.x, trail_end.z - buggy.global_position.z).length() < 2.0, "%.1f m" % trail_end.distance_to(buggy.global_position))
	_check("about a long drive's worth of trail", loaded.length() > 100.0 and loaded.length() < 220.0, "%.0f m, decoy %.0f m" % [loaded.length(), decoy.length()])
	var blocked := PackedStringArray()
	for trail: RaiderTrail in [loaded, decoy]:
		# The ends touch what's there: the cart they were robbed from, the buggy that left them.
		var path := trail.path()
		for i in range(8, path.size() - 8, 3):
			if _solid_at(path[i], 1.3):
				blocked.append("%s (%.0f, %.0f)" % [trail.name, path[i].x, path[i].z])
	_check("the Crawler can drive the whole trail (nothing solid on it)", blocked.is_empty(), ", ".join(blocked.slice(0, 4)))
	var fork := loaded.points[5]
	_check("the decoy splits off the loaded trail at the fork", decoy.points[1].distance_to(fork) < 0.5)
	_check("Tobin's cart is on the map", _is_stop_on_map("TobinsCart") and cart.interactable.prompt == "Look at the cart")
	_check("the camp still isn't", not _is_stop_on_map("WreckerCamp"))
	_check("but it's there in the rocks now", camp_decor.visible and _solid_at(tent_at, 0.6))

	# The cart.
	await _talk(cart, [])
	_check("looking at the cart: follow the tracks", GameState.quest_stage(&"fresh_tracks") == 1)
	_check("and the cart's off the map", not _is_stop_on_map("TobinsCart") and not PointOfInterest.is_present_for(cart.appear_flag, cart.gone_flag))

	# The fork.
	await _teleport(fork + Vector3(0, 0, 3), 180.0)
	await _wait_until(func() -> bool: return GameState.is_flag_set(&"heard_trail_fork"), 300)
	_check("at the fork, a word about the deeper tracks", GameState.is_flag_set(&"heard_trail_fork"))
	await _wait_until(func() -> bool: return not Dialogue.is_ambient_playing(), 1200)

	# The decoy.
	var scrap := GameState.scrap
	await _talk(_level().get_node("Landmarks/DecoyBuggy/Search"), [])
	_check("the light tracks end at an empty decoy buggy, with a little scrap", GameState.scrap == scrap + 15 and GameState.is_flag_set(&"trail_decoy_searched"))
	await _talk(_level().get_node("Landmarks/DecoyBuggy/Search"), [])
	_check("only once", GameState.scrap == scrap + 15)

	# The camp turns up as you near it.
	await _teleport(Vector3(-62, 0, -100), 90.0)
	await _wait_until(func() -> bool: return GameState.is_flag_set(&"raider_camp_known"), 600)
	_check("driving up on the camp puts it on the map", _is_stop_on_map("WreckerCamp") and camp_stop.display_name == "Wrecker Camp")
	_check("and in the journal", GameState.quest_stage(&"fresh_tracks") == 2 and "camp" in _stage_text(), _stage_text())
	await _wait_until(func() -> bool: return not Dialogue.is_ambient_playing(), 1200)

	# --- The camp -------------------------------------------------------------------------------------
	await _teleport(camp_stop.global_position + Vector3(0, 0, 3))
	await _stop_at("WreckerCamp", CAMP)
	var camp := _level()
	var enemies := camp.get_node("Enemies").get_child_count()
	_check("Kettle's crew hold the camp", enemies == 6 and camp.get_node_or_null("Enemies/Kettle") != null, "%d" % enemies)
	await _talk(camp.get_node("Stash"), [])
	_check("Tobin's crates can't be taken mid-fight", GameState.item_count(&"tobin_stock") == 0)
	await _talk(camp.get_node("SpotlightMast"), [])
	_check("nor the spotlight", not GameState.has_perk(&"spotlight"))
	await _win(func() -> bool: return GameState.is_flag_set(&"camp_cleared"))
	_check("beating the crew clears the camp", GameState.is_flag_set(&"camp_cleared") and camp.standing() == 0)
	await _frames(120)
	await _talk(camp.get_node("Stash"), [])
	_check("then Tobin's crates are yours", GameState.item_count(&"tobin_stock") == 1 and GameState.quest_stage(&"fresh_tracks") == 3)
	await _talk(camp.get_node("Stash"), [])
	_check("just the once", GameState.item_count(&"tobin_stock") == 1)
	await _talk(camp.get_node("SpotlightMast"), ["Take it for the Crawler."])
	_check("and the Wreckers' spotlight is the Crawler's", GameState.has_perk(&"spotlight"))

	await _drive_off()
	var exit := _level().get_node("Stops/WreckerCampExit") as Node3D
	_check("you drive out by the camp", _crawler().global_position.distance_to(exit.global_position) < 1.0)
	_check("and fast travel knows the camp now", (_level().get_node("Stops/WreckerCamp") as PointOfInterest).is_visited())
	GameState.clock_hours = 23.0
	await _frames(3)
	_check("at night the spotlight throws the headlights farther", _crawler().headlights_on() and is_equal_approx(_crawler().headlights_reach(), _crawler().spotlight_range) and _crawler().spotlight_range > _crawler().headlight_range, "%.0f m" % _crawler().headlights_reach())
	GameState.clock_hours = 12.0

	await _stop_at("WreckerCamp", CAMP)
	_check("the camp stays cleared", _level().get_node("Enemies").get_child_count() == 0 or _level().standing() == 0)
	await _drive_off()

	# --- Paid ----------------------------------------------------------------------------------------
	await _teleport(_level().get_node("Stops/MarrowGate").global_position + Vector3(0, 0, 4))
	await _stop_at("MarrowGate", OUTPOST)
	scrap = GameState.scrap
	await _talk(_level().get_node("Tobin"), ["Here. All of it."])
	_check("Tobin pays fifty for his stock", GameState.scrap == scrap + 50 and GameState.item_count(&"tobin_stock") == 0)
	_check("and the job's done", GameState.is_quest_done(&"fresh_tracks") and not GameState.is_flag_set(&"trail_active"))
	offered = await _talk(_level().get_node("Tobin"), ["See you around."])
	_check("he doesn't ask again", offered.size() > 0 and not "You look worried." in offered[0])
	await _drive_off()
	loaded = _level().get_node("RaiderTrails/Loaded") as RaiderTrail
	_check("the trail's gone from the road", loaded.marks == null or not loaded.marks.visible)
	_check("the camp stays on the map", _is_stop_on_map("WreckerCamp"))

	# --- Raiders' own tracks in a road chase --------------------------------------------------------
	var events := get_tree().get_first_node_in_group("road_events") as RoadEvents
	events.start_chase()
	await _wait_until(func() -> bool: return _raider_marks(events) != null and _raider_marks(events).mark_count() > 10, 600)
	var raider_marks := _raider_marks(events)
	_check("raider buggies in a chase leave pale tracks", raider_marks != null and raider_marks.mark_count() > 10)
	_check("which fade like the Crawler's", raider_marks != null and raider_marks.lifetime == 30.0)
	_finish()


func _raider_marks(events: RoadEvents) -> TreadMarks:
	for child in events.get_children():
		var marks := child as TreadMarks
		if marks and marks.color == TreadMarks.RAIDER_COLOR:
			return marks
	return null


func _finish() -> void:
	print("PLAYTHROUGH OK" if failures == 0 else "PLAYTHROUGH FAILED: %d" % failures)
	AudioManager.quit_quietly(0 if failures == 0 else 1)

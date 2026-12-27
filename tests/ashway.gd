extends Node
## The Ashway, milestone 1 (docs/REGION_ASHWAY.md): the pass north of the Cut
## opening once Rook's toll is settled; the map (green regrowth, ash fields,
## the switchback highway between ridges, scree short cuts, the dam, Kiln's
## chimneys, the aqueduct, pylons, the lookout); its music, radio and crew
## chatter; the map page; night camps and fast travel there; and the way back
## down. Run it like the playthroughs:
##
##   godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/ashway.tscn
##
## It ends with "PLAYTHROUGH OK" (exit code 0) or "PLAYTHROUGH FAILED: n".

const OUTPOST := "res://scenes/world/hubs/outpost.tscn"
const DUSTWAY := "res://scenes/world/overworld/overworld.tscn"
const ASHWAY := "res://scenes/world/overworld/ashway.tscn"
const DIALOGUE := "res://data/dialogue/ashway.dlg"

var failures := 0
var _ambient_lines: Array = []
@onready var main: Node = $Main


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	Dialogue.ambient_line_started.connect(func(line: Dictionary) -> void: _ambient_lines.append(line))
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
	var events := get_tree().get_first_node_in_group("road_events") as RoadEvents
	if events:
		events.distance_left = 1e9
	return _level()


func _stop(name: String) -> PointOfInterest:
	return _level().get_node_or_null("Stops/" + name) as PointOfInterest


func _on_map(stop: PointOfInterest) -> bool:
	return stop != null and stop.visible and stop.is_in_group("poi")


func _park(at: Vector3, yaw: float = 0.0) -> void:
	_crawler().arrive_at(Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), at))
	await _frames(5)


## Something solid standing within `radius` of `at` (props, rocks, ridges).
## Rays straight down, at the point and four around it: a solid's top is hit
## wherever the ray lands. (A shape query misses a sphere sitting wholly inside
## a thick ridge, because level geometry is hollow.)
func _solid_at(at: Vector3, radius: float) -> bool:
	var space: PhysicsDirectSpaceState3D = _level().get_world_3d().direct_space_state
	for offset: Vector3 in [Vector3.ZERO, Vector3(radius, 0, 0), Vector3(-radius, 0, 0), Vector3(0, 0, radius), Vector3(0, 0, -radius)]:
		var from: Vector3 = Vector3(at.x, 12.0, at.z) + offset
		var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 12.0, Layers.WORLD, [_crawler().get_rid()])
		var hit: Dictionary = space.intersect_ray(ray)
		if not hit.is_empty() and (hit.position as Vector3).y > 0.3:
			return true
	return false


func _albedo(node: Node) -> Color:
	var box := node as CSGShape3D
	return (box.material as ShaderMaterial).get_shader_parameter(&"albedo") if box and box.material else Color.BLACK


func _run() -> void:
	await _frames(3)
	main.new_game()
	await _arrive(OUTPOST)
	for flag in ["heard_radio_intro", "gate_open", "hint_drive", "hint_stop", "hint_travel", "hint_camp", "heard_leaving_gate"]:
		GameState.set_flag(StringName(flag))
	_level().get_node("ParkedCrawler")._on_interacted(null)
	await _arrive(DUSTWAY)

	# --- The pass opens once Rook's toll is settled --------------------------------------------------
	_check("before Rook's toll is settled, no way north", not GameState.is_flag_set(&"ashway_open") and not _on_map(_stop("AshwayPass")))
	GameState.set_flag(&"rook_paid")
	SceneLoader.change_level_to_file(DUSTWAY, "rust_pit")
	await _arrive(DUSTWAY)
	_check("paying Rook opens the pass north of the Cut", GameState.is_flag_set(&"ashway_open") and _on_map(_stop("AshwayPass")))
	var pass_stop := _stop("AshwayPass")
	_check("between the Cut's cliffs", pass_stop.global_position.distance_to(Vector3(30, 0, -118)) < 1.0 and pass_stop.interactable.prompt == "Take the old highway north")
	await _park(Vector3(30, 0, -104), 180.0)
	await _wait_until(func() -> bool: return GameState.is_flag_set(&"heard_pass_open"), 300)
	_check("and the radio says so as you near it", GameState.is_flag_set(&"heard_pass_open"))
	await _wait_until(func() -> bool: return not Dialogue.is_ambient_playing(), 1200)

	# --- Up the pass ----------------------------------------------------------------------------------
	pass_stop._on_interacted(_crawler())
	var ashway := await _arrive(ASHWAY)
	_check("the pass takes you up to the Ashway", ashway != null and ashway.scene_file_path == ASHWAY)
	if ashway == null:
		_finish()
		return
	_check("arriving at the foot of the highway", _crawler().global_position.distance_to((ashway.get_node("Stops/PassExit") as Node3D).global_position) < 1.0)
	_check("a region of its own: name, music, wind", ashway.get(&"region_name") == "The Ashway" and ashway.get(&"music_track") == &"ashway" and AudioManager.current_track == &"ashway" and ashway.get(&"ambience") == &"wind")
	_check("with its road track and Kiln's hub track written", MusicComposer.TRACKS.has(&"ashway") and MusicComposer.TRACKS.has(&"kiln"))
	_check("day and night run here too", get_tree().get_first_node_in_group("day_cycle") != null)
	await _wait_until(func() -> bool: return GameState.is_flag_set(&"heard_enter_ashway"), 300)
	_check("the radio (or the crew) greets you", GameState.is_flag_set(&"heard_enter_ashway"))

	# --- The ground ----------------------------------------------------------------------------------
	var grass := _albedo(ashway.get_node("Ground/Grass"))
	_check("green regrowth over the old burn", grass.g > grass.r * 1.3 and grass.g > grass.b * 1.3, str(grass))
	await _park(Vector3(-120, 0, 60))
	_check("grass underfoot off the road", _crawler().terrain == Terrain.DEFAULT)
	var on_grass := _crawler().top_speed(Terrain.get_params(Terrain.DEFAULT))
	await _park(Vector3(-85, 0, 72))
	_check("ash fields", _crawler().terrain == &"ash")
	var ash := Terrain.get_params(&"ash")
	var ash_color := _albedo(ashway.get_node("Ground/Ash1"))
	_check("grey, so the red tracks show on them", ash_color.s < 0.1 and ash_color.v < grass.v + 0.1)
	_check("ash is slow and thirsty", _crawler().top_speed(ash) < on_grass and float(ash.fuel) > float(Terrain.get_params(Terrain.DEFAULT).fuel))
	var style := Terrain.track_style(ash)
	_check("and holds deep tracks for a long time", float(style.width) > 1.2 and float(style.life) > 2.0)
	_check("with grey dust", (ash.dust as Color).s < 0.1 and (ash.dust as Color).a > 0.0)

	# --- The highway ---------------------------------------------------------------------------------
	var legs: Array[CSGBox3D] = []
	for child in ashway.get_node("Roads").get_children():
		if child is CSGBox3D and child.name.begins_with("Highway"):
			legs.append(child)
	var off_road := PackedStringArray()
	var blocked := PackedStringArray()
	for leg in legs:
		for t in [-0.45, -0.25, 0.0, 0.25, 0.45]:
			var at := leg.global_transform * Vector3(0, 0, leg.size.z * t)
			if Terrain.sample_at(ashway.get_world_3d(), at) != &"road":
				off_road.append("%s %.0f,%.0f" % [leg.name, at.x, at.z])
			if _solid_at(at, 1.6):
				blocked.append("%s %.0f,%.0f" % [leg.name, at.x, at.z])
	_check("a switchback highway, %d legs" % legs.size(), legs.size() >= 10)
	_check("road all the way", off_road.is_empty(), ", ".join(off_road.slice(0, 4)))
	_check("and nothing in the way on it", blocked.is_empty(), ", ".join(blocked.slice(0, 4)))
	var first := legs[0].global_transform * Vector3(0, 0, -legs[0].size.z * 0.5)
	var last_leg := legs[legs.size() - 1]
	var top := last_leg.global_transform * Vector3(0, 0, last_leg.size.z * 0.5)
	var dam := ashway.get_node("Landmarks/Dam") as Node3D
	_check("from the pass at the bottom...", first.distance_to(_stop("AshwayPass").global_position) < 4.0)
	_check("...to the Upper Works at the top", top.distance_to(dam.global_position) < 15.0, "%.0f m from the dam" % top.distance_to(dam.global_position))
	var ridges_crossed := 0
	var was_solid := false
	for i in 201:
		var at := first.lerp(top, i / 200.0)
		var solid := _solid_at(at, 0.3)
		if solid and not was_solid:
			ridges_crossed += 1
		was_solid = solid
	_check("ridges force the switchbacks (straight up crosses %d)" % ridges_crossed, ridges_crossed >= 3)
	_check("scree gaps make rough short cuts", Terrain.sample_at(ashway.get_world_3d(), Vector3(105, 0, 46)) == &"rubble" and not _solid_at(Vector3(105, 0, 46), 1.6))
	_check("the branch road west to Kiln", Terrain.sample_at(ashway.get_world_3d(), Vector3(-70, 0, -4)) == &"road")

	# --- Landmarks -----------------------------------------------------------------------------------
	var marks := ashway.get_node("Landmarks")
	var count := func(prefix: String) -> int: return marks.get_children().filter(func(c: Node) -> bool: return c.name.begins_with(prefix)).size()
	_check("the dam and its reservoir across the top", marks.has_node("Dam") and marks.has_node("Reservoir") and marks.has_node("WorksHall"))
	_check("Kiln's chimneys and domes in the west", count.call("KilnChimney") >= 4 and count.call("KilnDome") >= 2)
	_check("the dry aqueduct from the Works to Kiln", count.call("AqueductPier") > 10 and count.call("AqueductChannel") == 2)
	_check("Depot pylons up the highway", count.call("Pylon") >= 14, "%d" % count.call("Pylon"))
	_check("and the fire lookout", marks.has_node("LookoutCabin") and count.call("LookoutLeg") == 4)
	_check("a burnt forest of dead trees", ashway.get_node("Decor").get_children().filter(func(c: Node) -> bool: return c.name.begins_with("DeadTree")).size() >= 30)

	# --- The map page --------------------------------------------------------------------------------
	var map := MapView.extract(ashway)
	_check("the map page knows the Ashway", map.name == "The Ashway" and Color(map.background).is_equal_approx(grass))
	_check("with its ridges, roads and ash", map.solids.size() > 20 and map.patches.size() > 15)
	_check("and the pass on it", map.stops.any(func(s: Dictionary) -> bool: return s.name == "The Ashway Pass"))

	# --- Its radio and crew chatter ------------------------------------------------------------------
	var dlg := Dialogue.get_dialogue(DIALOGUE)
	var sections: Array = dlg.sections.keys()
	_check("low fuel, out of fuel and low hull calls", sections.has("low_fuel") and sections.has("out_of_fuel") and sections.has("low_hull"))
	_check("crew chatter for the Ashway", sections.has("crew_juno_6") and sections.has("crew_sable_6") and sections.has("crew_marten_4"))
	_check("radio as you pass the lookout, Kiln and the Works", sections.has("lookout") and sections.has("kiln_sight") and sections.has("near_works"))
	GameState.set_flag(&"ending_towns")
	_ambient_lines.clear()
	await _wait_until(func() -> bool: return not Dialogue.is_ambient_playing(), 1200)
	Dialogue.play_ambient(DIALOGUE, "enter_ashway")
	await _wait_until(func() -> bool: return not Dialogue.is_ambient_playing(), 1200)
	var static_heard := _ambient_lines.any(func(l: Dictionary) -> bool: return "Static" in str(l.get("text", "")))
	var dispatch_heard := _ambient_lines.any(func(l: Dictionary) -> bool: return str(l.get("name", "")) == "Dispatch")
	_check("after the Spillway's gates stayed open, the Depot's channel is static", static_heard and not dispatch_heard)
	GameState.set_flag(&"ending_towns", false)

	# --- Night camps and fast travel up here ---------------------------------------------------------
	await _park(Vector3(-120, 0, 60))
	GameState.clock_hours = 23.0
	await _frames(4)
	_check("you can make camp on the Ashway", _crawler().can_make_camp() and _crawler().focused_interactable == _crawler().camp_spot)
	var spot := _crawler().global_position
	_crawler().camp_spot.interact(_crawler())
	await _arrive(NightCamp.SCENE)
	_level().get_node("ParkedCrawler")._on_interacted(null)
	await _arrive(ASHWAY)
	_check("and drive on from where you camped", _crawler().global_position.distance_to(spot) < 1.0)
	GameState.clock_hours = 12.0
	await _park(Vector3(40, 0, -60))
	var names: Array = FastTravel.destinations(get_tree()).map(func(d: Dictionary) -> String: return d.name)
	_check("fast travel back to the pass", names.has("The Ashway Pass"), str(names))

	# --- Back down -----------------------------------------------------------------------------------
	_stop("AshwayPass")._on_interacted(_crawler())
	await _arrive(DUSTWAY)
	var exit := _level().get_node("Stops/AshwayPassExit") as Node3D
	_check("the pass takes you back down to the Dustway, by the Cut", _crawler().global_position.distance_to(exit.global_position) < 1.0)
	_finish()


func _finish() -> void:
	print("PLAYTHROUGH OK" if failures == 0 else "PLAYTHROUGH FAILED: %d" % failures)
	AudioManager.quit_quietly(0 if failures == 0 else 1)

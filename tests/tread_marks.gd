extends Node
## Tread marks: the Dustway's green ground, the red tracks the Crawler's back
## wheels leave on it, how they're laid (two tracks, joined end to end, none
## while parked, none across a jump), how they fade, how the ground shapes them
## (skids only on roads, wide and short-lived in sand, patchy on rubble, long-
## lived in mud), storms wearing them away, and none on the Reach's water.
## Run it like the playthroughs:
##
##   godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/tread_marks.tscn
##
## It ends with "PLAYTHROUGH OK" (exit code 0) or "PLAYTHROUGH FAILED: n".

const OUTPOST := "res://scenes/world/hubs/outpost.tscn"
const OVERWORLD := "res://scenes/world/overworld/overworld.tscn"
const REACH := "res://scenes/world/overworld/reach.tscn"
## Open grass, clear to the north; the main road west of the bridge, heading
## west along it; the south-west sand, heading east; the north-west rubble,
## heading east.
const GRASS_SPOT := Vector3(-150, 0, 30)
const ROAD_SPOT := Vector3(-55, 0, -9.3)
const ROAD_YAW := 103.0
const SAND_SPOT := Vector3(-62, 0, 34)
const RUBBLE_SPOT := Vector3(-98, 0, -50)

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


## No road events while we drive about.
func _quiet_road() -> void:
	var events := get_tree().get_first_node_in_group("road_events") as RoadEvents
	if events:
		events.distance_left = 1e9


func _drive(frames: int) -> void:
	Input.action_press("accelerate")
	await _frames(frames)
	Input.action_release("accelerate")


## Longest strip laid so far (its length along the track).
func _longest(marks: TreadMarks) -> float:
	var longest := 0.0
	for i in marks.mark_count():
		longest = maxf(longest, marks.strip(i).basis.z.length())
	return longest


func _teleport(at: Vector3, yaw_degrees: float) -> void:
	_crawler().arrive_at(Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_degrees)), at))
	await _frames(4)


func _is_green(color: Color) -> bool:
	return color.g > color.r * 1.3 and color.g > color.b * 1.3


func _is_red(color: Color) -> bool:
	return color.r > color.g * 3.0 and color.r > color.b * 3.0


func _run() -> void:
	await _frames(3)
	main.new_game()
	await _arrive(OUTPOST)
	for flag in ["heard_radio_intro", "gate_open", "hint_drive", "hint_stop", "hint_travel"]:
		GameState.set_flag(StringName(flag))
	_level().get_node("ParkedCrawler")._on_interacted(null)
	await _arrive(OVERWORLD)
	_quiet_road()
	var crawler := _crawler()

	# --- Green ground ------------------------------------------------------------------------------------
	var dirt := _level().get_node("Ground/Dirt") as CSGBox3D
	var ground_color: Color = (dirt.material as ShaderMaterial).get_shader_parameter(&"albedo")
	_check("the Dustway's open ground is green", _is_green(ground_color), str(ground_color))
	_check("and so is the pause map's background", _is_green(MapView.extract(_level()).background))
	_check("the HUD calls it grass", Terrain.get_params(Terrain.DEFAULT).name == "Grass")
	_check("no tracks before the Crawler moves", crawler.tread_marks() == null or crawler.tread_marks().mark_count() == 0)

	# --- Red tracks --------------------------------------------------------------------------------------
	await _teleport(GRASS_SPOT, 0.0)
	_check("out on the open grass", crawler.terrain == Terrain.DEFAULT, str(crawler.terrain))
	await _drive(150)
	var marks := crawler.tread_marks()
	_check("driving lays tread marks", marks != null and marks.mark_count() > 20, "%d marks" % (marks.mark_count() if marks else 0))
	if marks == null:
		_finish()
		return
	_check("they're red", _is_red(marks.color) and _is_red(crawler.tread_color), str(marks.color))
	var shader_color: Color = (marks.material_override as ShaderMaterial).get_shader_parameter(&"mark_color")
	_check("and the shader draws them red", _is_red(shader_color))
	_check("they're in the level, so they go with it", marks.get_parent() == _level())
	_check("strips are about tread_spacing long", _longest(marks) < crawler.tread_spacing * 2.0 and _longest(marks) >= crawler.tread_spacing * 0.99, "longest %.2f m" % _longest(marks))

	# Two tracks, one each side, the wheel rows apart, behind the Crawler.
	var last_a := marks.strip(0).origin
	var last_b := marks.strip(1).origin
	var apart := Vector2(last_a.x - last_b.x, last_a.z - last_b.z).length()
	_check("two tracks, as far apart as the wheel rows", absf(apart - 2.2) < 0.4, "%.2f m apart" % apart)
	var rear := crawler.global_position - Vector3(-sin(crawler.heading), 0.0, -cos(crawler.heading)) * 1.2
	var behind := Vector2(last_a.x - rear.x, last_a.z - rear.z).length()
	_check("and they end at the back wheels", behind < 1.1 + crawler.tread_spacing * 2.0, "%.2f m from the back axle" % behind)
	_check("they lie on the ground, just above the roads", absf(last_a.y - (crawler.global_position.y + marks.lift)) < 0.05)

	# Parked: nothing more.
	Input.action_press("handbrake")
	await _wait_until(func() -> bool: return crawler.speed() < 0.05, 300)
	Input.action_release("handbrake")
	var parked_count := marks.mark_count()
	await _frames(60)
	_check("a parked Crawler lays no more", marks.mark_count() == parked_count)

	# A jump (arriving somewhere) starts the tracks afresh: no strip across it.
	# Back along the road we came, so the way ahead is clear.
	var back := crawler.global_transform.basis.z.normalized() * 12.0
	crawler.arrive_at(Transform3D(crawler.global_transform.basis, crawler.global_position + back))
	await _drive(60)
	_check("a jump isn't joined up with a long strip", _longest(marks) < crawler.tread_spacing * 2.0, "longest %.2f m" % _longest(marks))

	# Fading.
	var shader := marks.material_override as ShaderMaterial
	_check("they fade out after a while", float(shader.get_shader_parameter(&"lifetime")) == marks.lifetime and marks.lifetime > 5.0)
	var newest := marks.born(0)
	var now := float(shader.get_shader_parameter(&"now"))
	_check("each mark knows when it was laid", newest > 0.0 and newest <= now and now - newest < 2.0 and marks.born(1) <= newest, "laid %.2f, now %.2f" % [newest, now])
	_check("and the shader's clock is the marks' clock", is_equal_approx(now, marks.now()))
	_check("a long drive reuses old marks instead of growing", marks.capacity >= 1000 and marks.multimesh.instance_count == marks.capacity)
	_check("on grass: full width, strength and life", is_equal_approx(marks.strip(0).basis.x.length(), crawler.tread_width) and marks.strength(0) == 1.0 and marks.life_scale(0) == 1.0)

	# --- The ground shapes them -------------------------------------------------------------------------
	# Roads: no marks from plain driving, only from skids and hard braking.
	await _teleport(ROAD_SPOT, ROAD_YAW)
	_check("on the main road", crawler.terrain == &"road", str(crawler.terrain))
	var before := marks.mark_count()
	await _drive(90)
	_check("driving straight down a road leaves no marks", marks.mark_count() == before and crawler.terrain == &"road", "%d new" % (marks.mark_count() - before))
	Input.action_press("accelerate")
	Input.action_press("handbrake")
	Input.action_press("steer_left")
	await _frames(30)
	Input.action_release("steer_left")
	Input.action_release("handbrake")
	Input.action_release("accelerate")
	_check("a handbrake slide does", marks.mark_count() > before + 4, "%d new" % (marks.mark_count() - before))
	_check("thin, faint, short-lived rubber", marks.strip(0).basis.x.length() < crawler.tread_width and marks.strength(0) < 1.0 and marks.life_scale(0) < 1.0)
	await _teleport(ROAD_SPOT, ROAD_YAW)
	await _drive(80)
	before = marks.mark_count()
	Input.action_press("brake")
	await _frames(20)
	Input.action_release("brake")
	_check("and so does braking hard", marks.mark_count() > before, "%d new" % (marks.mark_count() - before))

	# Sand: wide, soft ruts that blow over fast.
	await _teleport(SAND_SPOT, -90.0)
	_check("in the sand", crawler.terrain == &"sand", str(crawler.terrain))
	await _drive(120)
	_check("sand takes wide, soft ruts", marks.strip(0).basis.x.length() > crawler.tread_width * 1.3 and marks.strength(0) < 1.0, "%.2f m wide" % marks.strip(0).basis.x.length())
	_check("that blow over sooner", marks.life_scale(0) < 1.0)

	# Rubble: the tyres touch down here and there.
	await _teleport(RUBBLE_SPOT, -90.0)
	_check("on the rubble", crawler.terrain == &"rubble", str(crawler.terrain))
	before = marks.mark_count()
	var start := crawler.global_position
	await _drive(150)
	var full := 2.0 * crawler.global_position.distance_to(start) / crawler.tread_spacing
	var laid_here := marks.mark_count() - before
	_check("rubble leaves patchy tracks", crawler.terrain == &"rubble" and laid_here < full * 0.8 and laid_here > full * 0.3, "%d of about %d" % [laid_here, roundi(full)])

	# A dust storm wears them away.
	var events := get_tree().get_first_node_in_group("road_events") as RoadEvents
	var clock := marks.now()
	await _frames(30)
	var calm := marks.now() - clock
	events.storm_left = 10.0
	clock = marks.now()
	await _frames(30)
	var stormy := marks.now() - clock
	events.storm_left = 0.0
	_check("a dust storm wears tracks away faster", stormy > calm * 3.0, "%.2f s of wear in a storm, %.2f calm" % [stormy, calm])

	# --- The Reach's water -------------------------------------------------------------------------------
	SceneLoader.change_level_to_file(REACH, "causeway")
	await _arrive(REACH)
	_quiet_road()
	crawler = _crawler()
	_check("a new map starts with no tracks", crawler.tread_marks() == null or crawler.tread_marks().mark_count() == 0)
	var water := false
	for spot in [Vector3(-70, 0, -45), Vector3(105, 0, 70), Vector3(-105, 0, 62), Vector3(70, 0, -80)]:
		crawler.arrive_at(Transform3D(Basis(), spot))
		await _frames(3)
		if crawler.terrain == &"shallows":
			water = true
			break
	_check("found open water in the Reach", water)
	var before_water := crawler.tread_marks().mark_count() if crawler.tread_marks() else 0
	await _drive(90)
	var laid := (crawler.tread_marks().mark_count() if crawler.tread_marks() else 0) - before_water
	_check("no tracks through the shallows", crawler.speed() > 2.0 and crawler.terrain == &"shallows" and laid == 0, "%d marks, on %s" % [laid, crawler.terrain])

	# Mud: deep, wide tracks that last.
	var mud := false
	for spot in [Vector3(0, 0, -60), Vector3(-130, 0, -10), Vector3(60, 0, 80), Vector3(-20, 0, 85), Vector3(130, 0, 20)]:
		await _teleport(spot, 0.0)
		if crawler.terrain == &"mud":
			mud = true
			break
	_check("found open mud in the Reach", mud)
	await _drive(90)
	var mud_marks := crawler.tread_marks()
	_check("mud holds deep, wide tracks for longer", mud_marks != null and mud_marks.life_scale(0) > 1.5 and mud_marks.strip(0).basis.x.length() > crawler.tread_width * 1.1, "life x%.1f" % (mud_marks.life_scale(0) if mud_marks else 0.0))
	_finish()


func _finish() -> void:
	print("PLAYTHROUGH OK" if failures == 0 else "PLAYTHROUGH FAILED: %d" % failures)
	AudioManager.quit_quietly(0 if failures == 0 else 1)

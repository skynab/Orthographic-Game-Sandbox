extends Node
## Tread marks: the Dustway's green ground, the red tracks the Crawler's back
## wheels leave on it, how they're laid (two tracks, joined end to end, none
## while parked, none across a jump), how they fade, and none on the Reach's
## water. Run it like the playthroughs:
##
##   godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/tread_marks.tscn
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
	_check("no tracks before the Crawler moves", crawler.tread_marks() == null)

	# --- Red tracks --------------------------------------------------------------------------------------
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

	# --- The Reach's water -------------------------------------------------------------------------------
	SceneLoader.change_level_to_file(REACH, "causeway")
	await _arrive(REACH)
	_quiet_road()
	crawler = _crawler()
	_check("a new map starts with no tracks", crawler.tread_marks() == null)
	var water := false
	for spot in [Vector3(-70, 0, -45), Vector3(105, 0, 70), Vector3(-105, 0, 62), Vector3(70, 0, -80)]:
		crawler.arrive_at(Transform3D(Basis(), spot))
		await _frames(3)
		if crawler.terrain == &"shallows":
			water = true
			break
	_check("found open water in the Reach", water)
	await _drive(90)
	var laid := crawler.tread_marks().mark_count() if crawler.tread_marks() else 0
	_check("no tracks through the shallows", crawler.speed() > 2.0 and crawler.terrain == &"shallows" and laid == 0, "%d marks, on %s" % [laid, crawler.terrain])
	_finish()


func _finish() -> void:
	print("PLAYTHROUGH OK" if failures == 0 else "PLAYTHROUGH FAILED: %d" % failures)
	AudioManager.quit_quietly(0 if failures == 0 else 1)

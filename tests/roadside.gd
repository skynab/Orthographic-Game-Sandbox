extends Node
## Road events with people by the road (Roadside): Sable thumbing a lift and
## climbing aboard (or staying put), Hollis by his broken cart (and the wheel
## going back on when you help), an ambush's chains, barricade and scrappers
## (who dive clear, and the chains that snap as you drive through), the storm
## with nobody, one scene at a time, nothing that collides, scenes fading as
## you drive off, and the Reach. Run it like the playthroughs:
##
##   godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/roadside.tscn
##
## It ends with "PLAYTHROUGH OK" (exit code 0) or "PLAYTHROUGH FAILED: n".

const OUTPOST := "res://scenes/world/hubs/outpost.tscn"
const OVERWORLD := "res://scenes/world/overworld/overworld.tscn"
const REACH := "res://scenes/world/overworld/reach.tscn"
const AMBUSH := "res://scenes/world/zones/ambush.tscn"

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


func _physics_frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _wait_until(condition: Callable, limit: int) -> int:
	var n := 0
	while not condition.call() and n < limit:
		await _frames(1)
		n += 1
	return n


func _arrive(path: String) -> Node:
	await _wait_until(func() -> bool: return not SceneLoader.is_traveling and SceneLoader.current_level != null and SceneLoader.current_level.scene_file_path == path, 600)
	await _frames(8)
	return SceneLoader.current_level


func _crawler() -> Crawler:
	return get_tree().get_first_node_in_group("crawler") as Crawler


func _events() -> RoadEvents:
	return get_tree().get_first_node_in_group("road_events") as RoadEvents


func _roadsides() -> Array[Node]:
	return get_tree().get_nodes_in_group("roadside").filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())


## Drive straight on at `speed` for `frames` physics frames.
func _drive(speed: float, frames: int) -> void:
	var crawler := _crawler()
	for i in frames:
		crawler.velocity = Vector3(-sin(crawler.heading), 0.0, -cos(crawler.heading)) * speed
		await get_tree().physics_frame


## Fire `event` at speed, then play its conversation, picking the option that
## starts with `pick`. Returns the predicted stopping point.
func _event(event: String, pick: String) -> Vector3:
	await _drive(16.0, 15)
	var predicted := Roadside.stopping_point(_crawler())
	_events().trigger(event)
	await _frames(2)
	if pick.is_empty():
		return predicted
	await _finish(pick)
	return predicted


## Back to the open road outside Marrow Gate, stopped, hull full.
func _reset(crawler: Crawler, start: Transform3D) -> void:
	crawler.velocity = Vector3.ZERO
	crawler.global_transform = start
	crawler.heading = start.basis.get_euler().y
	GameState.crawler_hull = GameState.crawler_max_hull
	await _physics_frames(3)


func _finish(pick: String) -> void:
	var box: Control = main.get_node("UI/DialogBox")
	var guard := 0
	while Dialogue.is_active and guard < 80:
		guard += 1
		if Dialogue._runner.is_waiting_for_choice():
			var buttons: Array[Button] = box.choice_buttons()
			var index := buttons.size() - 1
			for i in buttons.size():
				if buttons[i].text.contains(pick):
					index = i
			Dialogue.choose(index)
		else:
			Dialogue.advance()
		await _frames(2)


func _blocked(ground: Vector3, crawler: Crawler) -> bool:
	var params := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 1.4, 1.0)
	params.shape = box
	params.transform = Transform3D(Basis(), ground + Vector3.UP * 0.9)
	params.collision_mask = Layers.WORLD
	params.exclude = [crawler.get_rid()]
	return not crawler.get_world_3d().direct_space_state.intersect_shape(params, 1).is_empty()


func _colliders(node: Node) -> int:
	var count := 1 if node is CollisionObject3D else 0
	for child in node.get_children():
		count += _colliders(child)
	return count


func _run() -> void:
	await _frames(3)
	main.new_game()
	await _arrive(OUTPOST)
	for flag in ["heard_radio_intro", "gate_open", "hint_drive", "hint_stop", "hint_travel"]:
		GameState.set_flag(StringName(flag))
	SceneLoader.change_level_to_file(OVERWORLD, "marrow_gate")
	await _arrive(OVERWORLD)
	var crawler := _crawler()
	var start := crawler.global_transform
	_events().distance_left = 1.0e9  # no random events during the test

	# --- Sable, thumb out ------------------------------------------------------------------------
	var predicted := await _event("hitchhiker", "")
	var scenes := _roadsides()
	var sable_scene: Roadside = scenes[0] if scenes.size() == 1 else null
	_check("the hitchhiker stands by the road as her line plays", Dialogue.is_active and sable_scene != null and sable_scene.kind == "hitchhiker" and sable_scene.people.size() == 1)
	await _physics_frames(40)
	_check("the Crawler stops where Roadside expected", predicted.distance_to(crawler.global_position) < 1.0, "%.2f m off" % predicted.distance_to(crawler.global_position))
	var gap := sable_scene.global_position.distance_to(crawler.global_position) if sable_scene else 0.0
	_check("she's a few metres off, on clear ground", gap > 3.5 and gap < 10.0 and not _blocked(sable_scene.global_position, crawler), "%.1f m" % gap)
	var to_crawler := (crawler.global_position - sable_scene.global_position).normalized()
	var facing := -sable_scene.global_transform.basis.z
	_check("she faces the Crawler, thumb out", facing.dot(to_crawler) > 0.9 and sable_scene.people[0].aiming)
	_check("nothing by the road collides", _colliders(sable_scene) == 0)
	await _finish("Not today")
	await _frames(70)
	_check("turned down, she stays by the road", is_instance_valid(sable_scene) and sable_scene.people.size() == 1 and not GameState.in_crew(&"sable"))
	await _drive(18.0, 200)
	await _frames(30)
	_check("and fades once the Crawler is well past", not is_instance_valid(sable_scene) or sable_scene.is_queued_for_deletion())

	await _event("hitchhiker", "Hop in")
	scenes = _roadsides()
	sable_scene = scenes[0] if scenes.size() == 1 else null
	_check("the second time, she hops in", GameState.in_crew(&"sable") and sable_scene != null and sable_scene.leaving)
	await _frames(100)
	_check("and walks to the Crawler and climbs aboard", is_instance_valid(sable_scene) and sable_scene.people.is_empty())

	# --- Hollis and his cart ------------------------------------------------------------------------
	await _drive(18.0, 200)
	await _reset(crawler, start)
	GameState.crawler_fuel = 40.0
	await _event("trader", "")
	scenes = _roadsides()
	var trader: Roadside = scenes[0] if scenes.size() == 1 else null
	_check("one scene at a time: Sable's is gone, Hollis's is up", trader != null and trader.kind == "trader")
	var cart: Node3D = trader.get_node("Cart") if trader else null
	_check("Hollis sits by a cart listing on its broken axle", trader.people.size() == 1 and cart != null and absf(cart.rotation.z) > 0.1)
	var fuel_before := GameState.crawler_fuel
	await _finish("Need a hand")
	await _frames(50)
	_check("helped, the wheel goes back on and the cart stands level", absf(cart.rotation.z) < 0.02 and GameState.crawler_fuel > fuel_before, "%.2f" % cart.rotation.z)
	await _reset(crawler, start)
	await _drive(18.0, 200)
	await _reset(crawler, start)
	await _event("trader", "Drive on")
	scenes = _roadsides()
	trader = scenes[0] if scenes.size() == 1 else null
	await _frames(50)
	cart = trader.get_node("Cart") if trader else null
	_check("driven past, his cart stays broken (even with his trust)", cart != null and absf(cart.rotation.z) > 0.1)

	# --- The ambush ------------------------------------------------------------------------------------
	await _drive(18.0, 200)
	await _reset(crawler, start)
	await _event("ambush", "")
	await _physics_frames(40)
	scenes = _roadsides()
	var ambush: Roadside = scenes[0] if scenes.size() == 1 else null
	var local := ambush.to_local(crawler.global_position) if ambush else Vector3.ZERO
	_check("chains strung across the road ahead, scrappers behind car doors", ambush != null and ambush.kind == "ambush" and ambush.people.size() == 3 and absf(local.x) < 0.5 and local.z > 5.0, "crawler at %s" % local)
	await _finish("Floor it")
	await _frames(40)
	var scattered := ambush.people.filter(func(p: Humanoid) -> bool: return p.get_meta(&"scattered", false)).size()
	_check("floored, the scrappers dive clear", scattered == 3 and not ambush.chains_snapped)
	await _drive(14.0, 60)
	_check("and the chains snap as the Crawler drives through", ambush.chains_snapped)
	_check("nothing at the barricade stopped the Crawler", ambush.to_local(crawler.global_position).z < -2.0, str(ambush.to_local(crawler.global_position)))

	await _drive(18.0, 120)
	await _reset(crawler, start)
	await _event("ambush", "Get out and fight")
	await _arrive(AMBUSH)
	_check("getting out to fight leaves the roadside behind", _roadsides().is_empty())
	SceneLoader.change_level_to_file(OVERWORLD, "marrow_gate")
	await _arrive(OVERWORLD)
	crawler = _crawler()
	_events().distance_left = 1.0e9

	# --- The storm, and the Reach --------------------------------------------------------------------
	await _event("storm", "")
	_check("a dust storm puts nobody by the road", _roadsides().is_empty())
	SceneLoader.change_level_to_file(REACH, "causeway")
	await _arrive(REACH)
	_events().distance_left = 1.0e9
	await _event("trader", "")
	scenes = _roadsides()
	_check("Hollis turns up by the Reach's roads too", scenes.size() == 1 and (scenes[0] as Roadside).people.size() == 1 and SceneLoader.current_level.is_ancestor_of(scenes[0]))
	await _finish("Drive on")

	print("PLAYTHROUGH OK" if failures == 0 else "PLAYTHROUGH FAILED: %d" % failures)
	AudioManager.quit_quietly(0 if failures == 0 else 1)

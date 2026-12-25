extends Node
## Paint jobs: Juno's garage Paint page (from her menu, or Tab on the upgrades),
## paying for a first coat and switching back for free, the two reward schemes
## (the Tern, Wrecker rust) staying locked until their jobs are done, the
## stripe and the tern decal, both Crawler models wearing the paint, the Status
## page naming it, and the paint surviving a save (in memory: no files).
## Run it like the playthroughs:
##
##   godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/paint.tscn
##
## It ends with "PLAYTHROUGH OK" (exit code 0) or "PLAYTHROUGH FAILED: n".

const OUTPOST := "res://scenes/world/hubs/outpost.tscn"
const OVERWORLD := "res://scenes/world/overworld/overworld.tscn"
## The garage's pages (its Page enum).
const UPGRADES_PAGE := 0
const PAINT_PAGE := 1

var failures := 0
var _options: PackedStringArray = []
@onready var main: Node = $Main
@onready var garage: Control = $Main/UI/Garage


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


func _arrive(path: String) -> Node:
	await _wait_until(func() -> bool: return not SceneLoader.is_traveling and _level() != null and _level().scene_file_path == path, 400)
	await _frames(8)
	return _level()


## Talk to someone, picking choices by their first words; stops when a pick
## isn't offered (or when the conversation hands over to the garage).
func _talk(who: Node, picks: Array) -> PackedStringArray:
	var offered := PackedStringArray()
	_options = []
	who._on_interacted(_player())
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


func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await _frames(2)
	event = InputEventAction.new()
	event.action = action
	event.pressed = false
	Input.parse_input_event(event)
	await _frames(2)


func _focus(id: StringName) -> void:
	garage.paint_row = CrawlerPaint.SCHEMES.map(func(e: Dictionary) -> StringName: return e.id).find(id)


func _hull_color(model: Node3D) -> Color:
	var hull := model.get_node("Body/Hull") as MeshInstance3D
	var material := hull.material_override as ShaderMaterial
	return material.get_shader_parameter(&"albedo") if material else Color.BLACK


func _decals(model: Node3D, prefix: String) -> int:
	var paint := model.get_node_or_null("Body/Paint")
	var count := 0
	if paint:
		for child in paint.get_children():
			if child.name.begins_with(prefix) and not child.is_queued_for_deletion():
				count += 1
	return count


func _run() -> void:
	await _frames(3)
	main.new_game()
	await _arrive(OUTPOST)
	for flag in ["heard_radio_intro", "gate_open", "hint_drive", "hint_stop", "hint_travel"]:
		GameState.set_flag(StringName(flag))
	GameState.give_scrap(100)
	var parked := _level().get_node("ParkedCrawler/Model") as Node3D
	await _frames(2)
	var courier := CrawlerPaint.scheme(&"courier")
	_check("a new Crawler wears Courier Ochre", CrawlerPaint.current() == &"courier" and _hull_color(parked).is_equal_approx(courier.body))

	# --- Juno's Paint page ---------------------------------------------------------------------------
	var offered := await _talk(_level().get_node("Juno"), ["Can you paint the Crawler?"])
	await _wait_until(func() -> bool: return garage.visible, 60)
	_check("Juno offers to paint the Crawler", offered.size() > 0 and "Can you paint the Crawler?" in offered[0])
	_check("and the garage opens on its Paint page", garage.visible and garage.page == PAINT_PAGE)
	_check("seven schemes, Courier Ochre in focus", CrawlerPaint.SCHEMES.size() == 7 and garage.selected_scheme() == &"courier")
	_check("the reward schemes are locked", not CrawlerPaint.is_unlocked(&"tern") and not CrawlerPaint.is_unlocked(&"wrecker"))

	var scrap := GameState.scrap
	_focus(&"river")
	_check("River Blue costs 20 scrap", CrawlerPaint.cost(&"river") == 20)
	_check("painting it works", garage.paint() and CrawlerPaint.current() == &"river" and GameState.scrap == scrap - 20, "%d scrap" % GameState.scrap)
	await _frames(2)
	var river := CrawlerPaint.scheme(&"river")
	_check("the parked Crawler is blue, with a cream cab", _hull_color(parked).is_equal_approx(river.body)
			and ((parked.get_node("Body/Cab") as MeshInstance3D).material_override as ShaderMaterial).get_shader_parameter(&"albedo").is_equal_approx(river.cab))
	_check("and Juno says so", garage.message.begins_with("Juno:"))
	_check("no stripe on River Blue", _decals(parked, "Stripe") == 0)
	_check("painting it again does nothing", not garage.paint() and GameState.scrap == scrap - 20)

	_focus(&"courier")
	_check("Courier Ochre is free to go back to", CrawlerPaint.cost(&"courier") == 0 and garage.paint() and GameState.scrap == scrap - 20)
	_focus(&"river")
	_check("and so is River Blue, once you've had it", CrawlerPaint.cost(&"river") == 0 and garage.paint() and GameState.scrap == scrap - 20)

	_focus(&"night")
	_check("Night Run costs 30", garage.paint() and GameState.scrap == scrap - 50)
	await _frames(2)
	_check("it has a red stripe over the cab, the top and both flanks", _decals(parked, "Stripe") == 4)

	_focus(&"tern")
	_check("the Tern's colours can't be had yet", not garage.paint() and CrawlerPaint.current() == &"night" and "Tern" in garage.message, garage.message)
	_focus(&"wrecker")
	_check("nor Wrecker rust", not garage.paint() and "Wrecker camp" in garage.message)

	GameState.scrap = 5
	_focus(&"sunset")
	_check("short of scrap: no paint", not garage.paint() and CrawlerPaint.current() == &"night" and "25 scrap" in garage.message, garage.message)
	GameState.give_scrap(100)

	# Tab flips between the pages.
	await _press(&"map")
	_check("the map button flips to the upgrades", garage.visible and garage.page == UPGRADES_PAGE)
	await _press(&"map")
	_check("and back to the paint", garage.page == PAINT_PAGE)
	await _press(&"ui_cancel")
	await _frames(4)
	_check("Esc leaves the garage, back to Juno", not garage.visible and Dialogue.is_active)
	Dialogue.abort()
	await _frames(3)

	# --- The reward schemes ---------------------------------------------------------------------------
	GameState.start_quest(&"juno_tern")
	GameState.complete_quest(&"juno_tern")
	_check("after the Tern job, its colours unlock, free", CrawlerPaint.is_unlocked(&"tern") and CrawlerPaint.cost(&"tern") == 0)
	scrap = GameState.scrap
	garage.open("paint")
	_focus(&"tern")
	_check("Juno paints the Tern's colours for nothing", garage.paint() and CrawlerPaint.current() == &"tern" and GameState.scrap == scrap)
	await _frames(2)
	_check("with a tern on the roof and both doors, and no stripe", _decals(parked, "TernRoof") == 2 and _decals(parked, "TernDoor") == 4 and _decals(parked, "Stripe") == 0)
	GameState.start_quest(&"fresh_tracks")
	GameState.complete_quest(&"fresh_tracks")
	_focus(&"wrecker")
	_check("after Tobin's job, Wrecker rust", CrawlerPaint.is_unlocked(&"wrecker") and garage.paint() and GameState.scrap == scrap - 15)
	_focus(&"tern")
	garage.paint()
	garage.close()

	# --- On the road, in the menus, in a save --------------------------------------------------------
	_level().get_node("ParkedCrawler")._on_interacted(_player())
	await _arrive(OVERWORLD)
	var tern := CrawlerPaint.scheme(&"tern")
	_check("the Crawler on the road wears it too", _hull_color(_crawler().model).is_equal_approx(tern.body) and _decals(_crawler().model, "TernRoof") == 2)
	_check("and its tracks are still red", _crawler().tread_color == TreadMarks.CRAWLER_COLOR)
	var status: String = main.get_node("UI/PauseMenu")._status_page()
	_check("the Status page names the paint", "Paint: The Tern" in status)
	var saved: Variant = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	GameState.set_flag(&"paint", "courier")
	await _frames(2)
	_check("(changing it repaints the Crawler at once)", _hull_color(_crawler().model).is_equal_approx(courier.body))
	GameState.from_dict(saved)
	_check("a save keeps the paint and what's been bought", CrawlerPaint.current() == &"tern" and CrawlerPaint.is_owned(&"night") and not CrawlerPaint.is_owned(&"salt"))
	_finish()


func _finish() -> void:
	print("PLAYTHROUGH OK" if failures == 0 else "PLAYTHROUGH FAILED: %d" % failures)
	AudioManager.quit_quietly(0 if failures == 0 else 1)

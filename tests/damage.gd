extends Node
## Visible damage: the hull's stages on the Crawler model (dents, the crooked
## bumper and loose panel, holes and a cracked windscreen), smoke by stage,
## dents following the paint, the coughing engine and flickering headlight,
## the low-hull warning, the parked Crawler showing the same, and a repair
## putting it all right. Run it like the playthroughs:
##
##   godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/damage.tscn
##
## It ends with "PLAYTHROUGH OK" (exit code 0) or "PLAYTHROUGH FAILED: n".

const OUTPOST := "res://scenes/world/hubs/outpost.tscn"
const OVERWORLD := "res://scenes/world/overworld/overworld.tscn"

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
	var events := get_tree().get_first_node_in_group("road_events") as RoadEvents
	if events:
		events.distance_left = 1e9
	return _level()


## Set the hull to `fraction` of full and give the model a few frames.
func _hull(fraction: float) -> void:
	GameState.crawler_hull = GameState.crawler_max_hull * fraction
	await _frames(4)


func _bumper_tilt(model: Node3D) -> float:
	return (model.get_node("Body/Bumper") as Node3D).rotation_degrees.z


func _mark_color(model: Node3D, kind: String) -> Color:
	for child in model.get_node("Body/DamageMarks").get_children():
		if child.name.begins_with(kind) and not child.is_queued_for_deletion():
			var mesh := child as MeshInstance3D
			if mesh and mesh.position.y < 1.6:
				return (mesh.material_override as ShaderMaterial).get_shader_parameter(&"albedo")
	return Color.BLACK


func _run() -> void:
	await _frames(3)
	main.new_game()
	await _arrive(OUTPOST)
	for flag in ["heard_radio_intro", "gate_open", "hint_drive", "hint_stop", "hint_travel"]:
		GameState.set_flag(StringName(flag))
	_level().get_node("ParkedCrawler")._on_interacted(null)
	await _arrive(OVERWORLD)
	var crawler := _crawler()
	var damage := crawler.damage
	var model := crawler.model

	# --- The stages ---------------------------------------------------------------------------------
	_check("the stages by hull: 80% sound, 75% scuffed, 50% battered, 25% wrecked, empty limping",
			CrawlerDamage.stage_for(0.8) == 0 and CrawlerDamage.stage_for(0.75) == 1 and CrawlerDamage.stage_for(0.5) == 2
			and CrawlerDamage.stage_for(0.25) == 3 and CrawlerDamage.stage_for(0.0) == 4 and CrawlerDamage.stage_for(1.0) == 0)
	await _hull(1.0)
	_check("a sound hull: no marks, a straight bumper, no smoke", damage.stage == 0 and damage.mark_count() == 0 and is_zero_approx(_bumper_tilt(model)) and damage.smoke_count() == 0)

	await _hull(0.7)
	await _frames(60)
	_check("scuffed: a few dents and a scratch", damage.stage == CrawlerDamage.SCUFFED and damage.mark_count("dent") == 3 and damage.mark_count("scratch") == 1, "%d marks" % damage.mark_count())
	_check("no smoke yet, bumper still straight", damage.smoke_count() == 0 and is_zero_approx(_bumper_tilt(model)))
	var paint := CrawlerPaint.scheme(CrawlerPaint.current())
	_check("dents are a darker shade of the paint", _mark_color(model, "Dent").is_equal_approx((paint.body as Color).darkened(CrawlerDamage.DENT_SHADE)))

	await _hull(0.45)
	await _wait_until(func() -> bool: return damage.smoke_count() > 0, 120)
	_check("battered: more dents, a crooked bumper and a loose panel", damage.stage == CrawlerDamage.BATTERED and damage.mark_count("dent") == 5 and damage.mark_count("scratch") == 3
			and _bumper_tilt(model) > 5.0 and model.get_node_or_null("Body/DamageMarks/LoosePanel") != null)
	_check("and light smoke from the engine", damage.smoke_count() > 0)
	_check("the Status page calls it battered", "(battered)" in String(main.get_node("UI/PauseMenu")._status_page()))
	var smoke := damage.get_children().filter(func(c: Node) -> bool: return c.name.begins_with("Smoke"))
	var light_smoke: Color = (smoke[0].material_override as StandardMaterial3D).albedo_color if not smoke.is_empty() else Color.BLACK
	_check("the smoke drifts up and is left behind", not smoke.is_empty() and (smoke[0] as Node3D).top_level)

	await _hull(0.2)
	await _frames(90)
	_check("wrecked: holes, soot and a cracked windscreen", damage.stage == CrawlerDamage.WRECKED and damage.mark_count("hole") == 3 and damage.mark_count("crack") == 3 and damage.mark_count("scorch") == 1)
	var wrecked_puffs := damage.smoke_count()
	smoke = damage.get_children().filter(func(c: Node) -> bool: return c.name.begins_with("Smoke") and not c.is_queued_for_deletion())
	var dark_smoke: Color = (smoke[smoke.size() - 1].material_override as StandardMaterial3D).albedo_color if not smoke.is_empty() else Color.WHITE
	_check("darker, thicker smoke", dark_smoke.v < light_smoke.v and wrecked_puffs >= 4, "%d puffs" % wrecked_puffs)
	await _wait_until(func() -> bool: return Dialogue.is_ambient_playing(), 120)
	_check("the radio warns you once the hull's this low", Dialogue.is_ambient_playing())
	await _wait_until(func() -> bool: return not Dialogue.is_ambient_playing(), 1200)

	# The engine coughs and the note wobbles; at night a headlight flickers.
	var pitches := PackedFloat32Array()
	for i in 60:
		await _frames(1)
		pitches.append(crawler._engine.pitch_scale)
	var low := 99.0
	var high := 0.0
	for p in pitches:
		low = minf(low, p)
		high = maxf(high, p)
	_check("a wrecked engine runs rough", high - low > 0.05, "pitch %.2f to %.2f" % [low, high])
	GameState.clock_hours = 23.0
	var energies := {}
	for i in 90:
		await _frames(1)
		energies[snappedf(crawler._headlights[0].light_energy, 0.01)] = true
	_check("and at night its left headlight flickers", energies.size() > 3, "%d levels" % energies.size())
	GameState.clock_hours = 12.0

	await _hull(0.0)
	await _frames(60)
	_check("an empty hull limps along in black smoke", damage.stage == CrawlerDamage.LIMPING and damage.smoke_count() >= 6, "%d puffs" % damage.smoke_count())

	# A repaint recolours the dents.
	GameState.set_flag(&"paint", "river")
	await _frames(4)
	_check("repainting recolours the dents", _mark_color(model, "Dent").is_equal_approx((CrawlerPaint.scheme(&"river").body as Color).darkened(CrawlerDamage.DENT_SHADE)))

	# --- Parked, and repaired ------------------------------------------------------------------------
	await _hull(0.2)
	_level().get_node("Stops/MarrowGate")._on_interacted(crawler)
	await _arrive(OUTPOST)
	var parked := _level().get_node("ParkedCrawler/Model") as Node3D
	var parked_damage := parked.get_node("Damage") as CrawlerDamage
	await _frames(60)
	_check("the parked Crawler shows the same damage, smoke and all", parked_damage.stage == CrawlerDamage.WRECKED and parked_damage.mark_count("hole") == 3 and parked_damage.smoke_count() > 0)
	GameState.repair_crawler()
	await _frames(100)
	_check("a repair puts it right: no marks, no smoke, bumper straight", parked_damage.stage == 0 and parked_damage.mark_count() == 0 and parked_damage.smoke_count() == 0 and is_zero_approx(_bumper_tilt(parked)))
	_finish()


func _finish() -> void:
	print("PLAYTHROUGH OK" if failures == 0 else "PLAYTHROUGH FAILED: %d" % failures)
	AudioManager.quit_quietly(0 if failures == 0 else 1)

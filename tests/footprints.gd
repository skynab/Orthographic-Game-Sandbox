extends Node
## Footprints: the courier's boot prints on foot (one a stride, left and right
## in turn, pointing the way you walked, dark on any floor), none while
## standing or across a jump, a scuff along a dash, fading like the Crawler's
## tracks, and gone with the level. Run it like the playthroughs:
##
##   godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/footprints.tscn
##
## It ends with "PLAYTHROUGH OK" (exit code 0) or "PLAYTHROUGH FAILED: n".

const OUTPOST := "res://scenes/world/hubs/outpost.tscn"
const TERN := "res://scenes/world/zones/tern_wreck.tscn"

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


func _player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player


func _arrive(path: String) -> Node:
	await _wait_until(func() -> bool: return not SceneLoader.is_traveling and _level() != null and _level().scene_file_path == path, 400)
	await _frames(8)
	return _level()


func _walk(action: StringName, frames: int) -> void:
	Input.action_press(action)
	await _frames(frames)
	Input.action_release(action)


func _run() -> void:
	await _frames(3)
	main.new_game()
	await _arrive(OUTPOST)
	for flag in ["heard_radio_intro", "hint_move", "hint_pause", "hint_drive", "hint_stop", "hint_travel"]:
		GameState.set_flag(StringName(flag))
	Dialogue.abort()
	await _frames(5)
	var player := _player()
	_check("no prints before you've moved", not is_instance_valid(player._prints) or player.footprints().mark_count() == 0)

	# --- Walking --------------------------------------------------------------------------------------
	var start := player.global_position
	await _walk(&"move_right", 45)
	var walked := Vector2(player.global_position.x - start.x, player.global_position.z - start.z).length()
	var prints := player.footprints()
	var expected := walked / player.stride
	_check("walking leaves a print a stride", absf(prints.mark_count() - expected) <= 1.5, "%d prints over %.1f m" % [prints.mark_count(), walked])
	_check("boot-shaped, and dark on any floor", prints.pattern == TreadMarks.Pattern.BOOT and prints.color.v < 0.2 and prints.color.a <= 0.7)
	_check("in the level, so they go with it", prints.get_parent() == _level())
	var a := prints.strip(0)
	var b := prints.strip(1)
	var side := Vector2(a.origin.x - b.origin.x, a.origin.z - b.origin.z).dot(Vector2(0, 1))
	_check("left foot, right foot", absf(absf(side) - player.foot_spacing * 2.0) < 0.05, "%.2f m apart" % absf(side))
	var along := Vector2(a.basis.z.x, a.basis.z.z).normalized()
	_check("pointing the way you walked (east)", along.dot(Vector2(1, 0)) > 0.95)
	_check("a boot's size", is_equal_approx(a.basis.x.length(), player.print_size.x) and is_equal_approx(a.basis.z.length(), player.print_size.y))
	_check("on the floor, not under it", a.origin.y > player.global_position.y and a.origin.y - player.global_position.y < 0.1)

	# --- Standing, jumping ---------------------------------------------------------------------------
	await _frames(30)
	var standing := prints.mark_count()
	await _frames(60)
	_check("standing still leaves no more", prints.mark_count() == standing)
	player.arrive_at(Transform3D(Basis(), player.global_position + Vector3(0, 0, 6)))
	await _frames(4)
	_check("arriving somewhere lays nothing", prints.mark_count() == standing)

	# --- A dash ---------------------------------------------------------------------------------------
	# From the spawn, where the way east is clear.
	player.arrive_at(Transform3D(Basis(), start))
	await _frames(4)
	Input.action_press("move_right")
	await _frames(4)
	Input.action_press("dash")
	await _frames(2)
	Input.action_release("dash")
	await _frames(20)
	Input.action_release("move_right")
	var scuffs := player.scuffs()
	_check("a dash leaves a scuff along its path", scuffs != null and scuffs.mark_count() >= 1)
	if scuffs:
		_check("as long as the dash", scuffs.strip(0).basis.z.length() > 1.5, "%.1f m" % scuffs.strip(0).basis.z.length())
		_check("fainter than a print, and gone sooner", scuffs.color.a < prints.color.a and scuffs.lifetime < prints.lifetime)

	# --- Options: tracks and prints off ------------------------------------------------------------
	var trail_marks := TreadMarks.new()
	trail_marks.always_shown = true
	_level().add_child(trail_marks)
	Settings.ground_marks = false
	Settings.apply()
	_check("Options can switch tracks and prints off", not prints.visible and (scuffs == null or not scuffs.visible))
	_check("but not the Wrecker trail Tobin's job needs", trail_marks.visible)
	Settings.ground_marks = true
	Settings.apply()
	_check("and on again", prints.visible)
	trail_marks.queue_free()

	# --- Fading, and gone with the level ------------------------------------------------------------
	_check("prints fade after a while", prints.lifetime == player.print_life and prints.lifetime > 5.0 and prints.lifetime < 60.0)
	_check("and the Crawler's tracks are still red", TreadMarks.CRAWLER_COLOR.r > 0.6 and TreadMarks.FOOTPRINT_COLOR != TreadMarks.CRAWLER_COLOR)
	SceneLoader.change_level_to_file(TERN, "arrival")
	await _arrive(TERN)
	player = _player()
	_check("a new level starts clean", not is_instance_valid(player._prints) or player._prints.mark_count() == 0)
	await _walk(&"move_up", 60)
	_check("and prints there too", player.footprints().mark_count() > 3 and player.footprints().get_parent() == _level())

	# --- Enemies leave prints too --------------------------------------------------------------------
	player.is_invulnerable = true
	var shared := player.footprints()
	var before_enemies := shared.mark_count()
	for path in ["res://scenes/enemies/rusher.tscn", "res://scenes/enemies/swarmer.tscn"]:
		var enemy := (load(path) as PackedScene).instantiate() as Enemy
		enemy.start_idle = true
		_level().get_node("Enemies").add_child(enemy)
		enemy.global_position = player.global_position + Vector3(6, 0, 4)
		enemy.reset_physics_interpolation()
	await _frames(2)
	for node in get_tree().get_nodes_in_group("enemy"):
		var enemy := node as Enemy
		if enemy.global_position.distance_to(player.global_position) < 9.0:
			enemy.state_machine.transition_to(&"Chase")
	await _frames(70)
	var rusher: Enemy = null
	var rat: Enemy = null
	for node in get_tree().get_nodes_in_group("enemy"):
		var enemy := node as Enemy
		if enemy.footprints() and enemy.scene_file_path.ends_with("rusher.tscn"):
			rusher = enemy
		elif enemy.footprints() and enemy.scene_file_path.ends_with("swarmer.tscn"):
			rat = enemy
	_check("enemies chasing you leave prints", rusher != null and shared.mark_count() > before_enemies)
	_check("into the same prints as yours (one set per level)", rusher != null and rusher.footprints() == shared)
	_check("scrap rats leave little paw prints", rat != null and rat.print_size.x < player.print_size.x * 0.6)
	var dredger := (load("res://scenes/enemies/dredger.tscn") as PackedScene).instantiate() as Enemy
	var sump := (load("res://scenes/enemies/sump_engine.tscn") as PackedScene).instantiate() as Enemy
	_check("the big machines (the Dredger, the Sump Engine) don't", not dredger.leaves_prints and not sump.leaves_prints)
	dredger.free()
	sump.free()
	_finish()


func _finish() -> void:
	print("PLAYTHROUGH OK" if failures == 0 else "PLAYTHROUGH FAILED: %d" % failures)
	AudioManager.quit_quietly(0 if failures == 0 else 1)

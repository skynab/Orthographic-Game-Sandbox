extends Node
## Frame-rate sweep: loads every level in main.tscn's debug list, warms up for a
## second, then measures 4 seconds while walking (or driving) forward. Needs a
## real window (not --headless), since it measures rendering:
##
##   godot --path . res://tests/perf.tscn
##
## Prints a table and "PERF OK", or "PERF SLOW: n" for levels averaging under
## 55 fps or with frames under 40 fps after warm-up. Numbers depend on the
## machine; the same machine before and after a change is the useful comparison.

const MEASURE_MS := 4000
const WARMUP_FRAMES := 60
const MIN_AVERAGE := 55.0
const MIN_WORST := 40.0

@onready var main: Node = $Main


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	_run.call_deferred()


func _run() -> void:
	for i in 3:
		await get_tree().process_frame
	main.new_game()
	for flag in ["heard_radio_intro", "gate_open", "tern_known", "cut_known", "spillway_known", "yard_known",
			"hint_move", "hint_fight", "hint_pause", "hint_drive", "hint_stop", "hint_crew", "hint_travel", "heard_enter_reach"]:
		GameState.set_flag(StringName(flag))
	var slow := 0
	print("%-22s %8s %8s" % ["level", "avg fps", "worst"])
	for scene: PackedScene in main.debug_levels:
		SceneLoader.change_level(scene)
		for i in WARMUP_FRAMES:
			await get_tree().process_frame
		var player := get_tree().get_first_node_in_group("player") as Player
		if player:
			player.is_invulnerable = true
		var action := &"accelerate" if get_tree().get_first_node_in_group("crawler") else &"move_up"
		Input.action_press(action)
		var start := Time.get_ticks_msec()
		var last := start
		var frames := 0
		var worst := 1000.0
		while Time.get_ticks_msec() - start < MEASURE_MS:
			await get_tree().process_frame
			var now := Time.get_ticks_msec()
			worst = minf(worst, 1000.0 / maxf(now - last, 1))
			last = now
			frames += 1
		Input.action_release(action)
		var average := frames * 1000.0 / (Time.get_ticks_msec() - start)
		var flag := ""
		if average < MIN_AVERAGE or worst < MIN_WORST:
			flag = "  <- slow"
			slow += 1
		print("%-22s %8.1f %8.1f%s" % [scene.resource_path.get_file().get_basename(), average, worst, flag])
	SaveManager.delete_save()
	print("PERF OK" if slow == 0 else "PERF SLOW: %d" % slow)
	AudioManager.quit_quietly(slow)

extends Node
## Positional sound: a sound in the middle of the screen plays centred and at
## full volume, one to the side pans that way, one off-screen is quieter, one
## far away isn't played, plain sounds stay centred, every pooled player has
## its own panner bus that sends to SFX, and a real enemy's sounds pan toward
## its side of the screen. Then the music: every track is a 32-bar song whose
## sections differ, with a bridge up a fourth that leads home, no clipping, the
## same notes every render, the wanted track rendered first, and old caches
## cleared. Run it like the playthroughs:
##
##   godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/audio.tscn
##
## It ends with "PLAYTHROUGH OK" (exit code 0) or "PLAYTHROUGH FAILED: n".

const ARENA := "res://scenes/world/combat_arena.tscn"
const TURRET := "res://scenes/enemies/turret.tscn"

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


func _playing() -> int:
	return AudioManager._players.filter(func(p: AudioStreamPlayer) -> bool: return p.playing).size()


## The world point at a screen position (-1..1 each way) on the ground.
func _world_at(camera: Camera3D, n: Vector2) -> Vector3:
	var size := camera.get_viewport().get_visible_rect().size
	var screen := Vector2((n.x + 1.0) * 0.5 * size.x, (n.y + 1.0) * 0.5 * size.y)
	var origin := camera.project_ray_origin(screen)
	var dir := camera.project_ray_normal(screen)
	var t := (0.0 - origin.y) / dir.y
	return origin + dir * t


func _run() -> void:
	await _frames(3)

	# --- The buses -------------------------------------------------------------------------------
	var buses_ok := true
	for i in AudioManager.POOL_SIZE:
		var bus := AudioServer.get_bus_index("SFX_Pan%d" % i)
		buses_ok = buses_ok and bus >= 0 and AudioServer.get_bus_send(bus) == &"SFX" and AudioServer.get_bus_effect(bus, 0) is AudioEffectPanner and AudioServer.get_bus_index(&"SFX") < bus
	_check("each pooled player has its own panner bus, sending to SFX", buses_ok)

	# --- Placement -------------------------------------------------------------------------------
	SceneLoader.change_level_to_file(ARENA)
	await _wait_until(func() -> bool: return not SceneLoader.is_traveling and SceneLoader.current_level != null and SceneLoader.current_level.scene_file_path == ARENA, 400)
	await _frames(30)
	var camera := get_tree().get_first_node_in_group("pixel_camera") as Camera3D
	var middle := AudioManager.placement(_world_at(camera, Vector2.ZERO))
	_check("mid-screen: centred, full volume", absf(middle.x) < 0.02 and absf(middle.y) < 0.1, str(middle))
	var right := AudioManager.placement(_world_at(camera, Vector2(0.8, 0.0)))
	var left := AudioManager.placement(_world_at(camera, Vector2(-0.8, 0.0)))
	_check("to the right pans right, to the left pans left", right.x > 0.5 and left.x < -0.5 and absf(right.x + left.x) < 0.02, "%s %s" % [right, left])
	var edge := AudioManager.placement(_world_at(camera, Vector2(0.0, 0.99)))
	_check("at the screen's edge, a little quieter", edge.y < -2.5 and edge.y > -3.5 and absf(edge.x) < 0.05, str(edge))
	var beyond := AudioManager.placement(_world_at(camera, Vector2(3.0, 0.0)))
	_check("a screen off to the side: well down and hard over", beyond.y < -10.0 and is_equal_approx(beyond.x, AudioManager.PAN_STRENGTH), str(beyond))

	# --- Playing ----------------------------------------------------------------------------------
	AudioManager.stop_all()
	await _frames(2)
	AudioManager.play_sfx_at(&"clank", _world_at(camera, Vector2(0.8, 0.0)))
	var slot := AudioManager.last_slot(&"clank")
	_check("a positional sound plays panned", slot >= 0 and AudioManager.pan_of(slot) > 0.5 and _playing() == 1)
	AudioManager.stop_all()
	await _frames(2)
	AudioManager.play_sfx(&"clank")
	slot = AudioManager.last_slot(&"clank")
	_check("a plain sound on the same player is centred again", slot >= 0 and is_zero_approx(AudioManager.pan_of(slot)))
	AudioManager.stop_all()
	await _frames(2)
	AudioManager.play_sfx_at(&"slam", _world_at(camera, Vector2(12.0, 0.0)))
	_check("a sound far off-screen isn't played at all", _playing() == 0)

	# --- A real enemy ---------------------------------------------------------------------------------
	# A turret, because it stays put.
	var enemy := (load(TURRET) as PackedScene).instantiate() as Enemy
	SceneLoader.current_level.add_child(enemy)
	enemy.global_position = Vector3(0, 0, 4)
	var player := get_tree().get_first_node_in_group("player") as Player
	await _frames(5)
	_check("a turret in the arena, and the player", enemy.is_inside_tree() and player != null)
	if player:
		for side: float in [1.0, -1.0]:
			# Stand so the enemy is a few metres to one side of the screen.
			var screen_right := camera.global_transform.basis.x
			screen_right.y = 0.0
			player.arrive_at(Transform3D(Basis(), enemy.global_position - screen_right.normalized() * 8.0 * side))
			await _frames(60)
			AudioManager.stop_all()
			await _frames(2)
			enemy._on_hit(DamageInfo.create(0, Vector3.ZERO, player))
			slot = AudioManager.last_slot(&"enemy_hurt")
			var pan := AudioManager.pan_of(slot) if slot >= 0 else 0.0
			_check("an enemy %s of the player is heard on the %s" % ["right" if side > 0 else "left", "right" if side > 0 else "left"], slot >= 0 and pan * side > 0.2, "pan %.2f" % pan)

	await _music()

	print("PLAYTHROUGH OK" if failures == 0 else "PLAYTHROUGH FAILED: %d" % failures)
	AudioManager.quit_quietly(0 if failures == 0 else 1)


## Root-mean-square difference between section `a` and section `b` of `buf`.
func _section_diff(buf: PackedFloat32Array, a: int, b: int) -> float:
	var n := buf.size() / MusicComposer.FORM.size()
	var sum := 0.0
	var count := 0
	for i in range(0, n, 8):
		var d := buf[b * n + i] - buf[a * n + i]
		sum += d * d
		count += 1
	return sqrt(sum / count)


func _music() -> void:
	var lengths_ok := true
	var bridges_ok := true
	for track in MusicComposer.track_names():
		var def: Dictionary = MusicComposer.TRACKS[track]
		var chords: Array = def.chords
		var song := MusicComposer.song_chords(track)
		lengths_ok = lengths_ok and song.size() == MusicComposer.song_bars() and song.size() == 32
		# The bridge (bars 16-23): the first half up a fourth, then home.
		var first: Array = song[16]
		var up: int = posmod(int(first[0]) - int(chords[0][0]), 12)
		bridges_ok = bridges_ok and up == 5 and song[22] == chords[6] and song[23] == chords[7] and song.slice(0, 8) == chords
	_check("every track is a 32-bar song (A, A2, B, A3)", lengths_ok)
	_check("each bridge goes up a fourth and leads back home", bridges_ok)

	var road := MusicComposer.render(&"road")
	var step := 60.0 / float(MusicComposer.TRACKS[&"road"].bpm) / 4.0
	var expected := int(MusicComposer.song_bars() * MusicComposer.STEPS_PER_BAR * step * ChipSynth.RATE)
	_check("the road track loops at exactly its 32 bars", road.size() == expected, "%.1f s" % (road.size() / float(ChipSynth.RATE)))
	var peak := 0.0
	for i in range(0, road.size(), 2):
		peak = maxf(peak, absf(road[i]))
	_check("and never clips", peak <= MusicComposer.PEAK + 0.001 and peak > 0.5, "peak %.3f" % peak)
	var a2 := _section_diff(road, 0, 1)
	var bridge := _section_diff(road, 0, 2)
	var a3 := _section_diff(road, 0, 3)
	_check("each section sounds different from the first, the bridge most", a2 > 0.03 and a3 > 0.03 and bridge > maxf(a2, a3) * 1.5, "A2 %.3f B %.3f A3 %.3f" % [a2, bridge, a3])
	_check("the same notes every time it renders", MusicComposer.render(&"road") == road)

	AudioManager.play_music(&"boss")
	_check("the track a level asks for is the next one rendered", AudioManager._wanted_track == &"boss")
	var stale := AudioManager.CACHE_DIR.path_join("hub_v0.pcm")
	var file := FileAccess.open(stale, FileAccess.WRITE)
	file.store_8(0)
	file.close()
	AudioManager._clear_old_cache()
	var current := AudioManager.CACHE_DIR.path_join("hub_v%d.pcm" % MusicComposer.VERSION)
	_check("music cached by an older version is cleared, the current kept", not FileAccess.file_exists(stale) and (FileAccess.file_exists(current) or not AudioManager.is_music_ready(&"hub")))

extends Node
## All game audio, generated in code (ChipSynth): no audio files.
## - Sound effects (SfxBank) are rendered at startup: play_sfx(&"hit").
## - Music (MusicComposer) renders on a background thread, cached in
##   user://audio_cache. Levels pick a track with a `music_track` property on
##   their root; play_music() crossfades. A track that isn't ready yet starts as
##   soon as it is.
## - Dialogue voice blips, and the Crawler's looping engine hum.
## - Positional sound: play_sfx_at(&"slam", where) pans a sound toward the side
##   of the screen it happens on and quietens it the further off-screen it is.
##   Each pooled player has its own bus with a panner, sending to SFX.

const POOL_SIZE := 12
const BLIP_RATE := 22050
const BLIP_SECONDS := 0.045
const BLIP_HZ := 520.0
const MUSIC_DB := -9.0
const CACHE_DIR := "user://audio_cache"
## How far a sound at the screen's edge pans (1 = all the way to one speaker).
const PAN_STRENGTH := 0.7
## Quieter toward the edge of the screen, by this much at the edge.
const EDGE_DB := -3.0
## And by this much per screen-width beyond it.
const OFFSCREEN_DB_PER_SCREEN := -18.0
## Sounds this quiet aren't played at all.
const SILENT_DB := -40.0

## Count of blips played (handy for tests and debugging).
var blips_played := 0
## name -> AudioStreamWAV
var sfx: Dictionary = {}
var engine_stream: AudioStreamWAV
## Region ambience (see SfxBank.build_ambience), chosen by a level's `ambience`.
var ambience: Dictionary = {}
var _ambience_player: AudioStreamPlayer
const AMBIENCE_DB := -16.0
## The track that should be playing (even if it's still rendering).
var current_track := &""

var _players: Array[AudioStreamPlayer] = []
var _panners: Array[AudioEffectPanner] = []
var _last_slot: Dictionary = {}
var _blip_player: AudioStreamPlayer
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _music: Dictionary = {}
var _render_thread: Thread
var _abort_render := false
var _music_mutex := Mutex.new()
## current_track, for the render thread (read under the mutex).
var _wanted_track := &""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.bus = _pan_bus(i)
		add_child(player)
		_players.append(player)
	_blip_player = AudioStreamPlayer.new()
	_blip_player.bus = &"SFX"
	_blip_player.stream = _make_blip()
	_blip_player.volume_db = -10.0
	add_child(_blip_player)
	_music_a = AudioStreamPlayer.new()
	_music_b = AudioStreamPlayer.new()
	for player in [_music_a, _music_b]:
		player.volume_db = -80.0
		player.bus = &"Music"
		add_child(player)
	sfx = SfxBank.build_all()
	engine_stream = SfxBank.build_engine()
	ambience = SfxBank.build_ambience()
	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.bus = &"SFX"
	_ambience_player.volume_db = AMBIENCE_DB
	add_child(_ambience_player)
	EventBus.level_changed.connect(_on_level_changed)
	_render_thread = Thread.new()
	_render_thread.start(_render_music)


## Silence everything (before quitting: a stream still playing at exit is
## reported as a leak, and stopping takes the audio thread a frame or two).
func stop_all() -> void:
	for player in _players + [_blip_player, _music_a, _music_b, _ambience_player]:
		if player:
			player.stop()
			player.stream = null
	for crawler in get_tree().get_nodes_in_group("crawler"):
		for child in crawler.get_children():
			if child is AudioStreamPlayer:
				child.stop()
				child.stream = null


## Stop all sound, let the audio thread let go of it, then quit.
func quit_quietly(code: int = 0) -> void:
	stop_all()
	GameFeel.stop_rumble()
	await get_tree().create_timer(0.25, true, false, true).timeout
	get_tree().quit(code)


func _exit_tree() -> void:
	stop_all()
	_abort_render = true
	if _render_thread and _render_thread.is_started():
		_render_thread.wait_to_finish()


## Play a sound effect by name, with a little random pitch so repeats don't drone.
func play_sfx(id: StringName, volume_db: float = 0.0, pitch: float = 1.0, variance: float = 0.05) -> void:
	_play(id, volume_db, 0.0, pitch, variance)


## Play a sound effect that happens at `where` in the world: panned toward its
## side of the screen, and quieter (or not played) the further off-screen it is.
func play_sfx_at(id: StringName, where: Vector3, volume_db: float = 0.0, pitch: float = 1.0, variance: float = 0.05) -> void:
	var placed := placement(where)
	if volume_db + placed.y <= SILENT_DB:
		return
	_play(id, volume_db + placed.y, placed.x, pitch, variance)


## Where a sound at `where` sits: x is its pan (-1 left to 1 right), y its
## change in volume (dB). Centred and unchanged when there's no game camera.
func placement(where: Vector3) -> Vector2:
	var camera := get_tree().get_first_node_in_group("pixel_camera") as Camera3D
	if camera == null or not camera.is_inside_tree():
		return Vector2.ZERO
	var size := Vector2(camera.get_viewport().get_visible_rect().size)
	if size.x <= 0.0 or size.y <= 0.0:
		return Vector2.ZERO
	var screen := camera.unproject_position(where)
	# -1..1 across the screen each way; beyond 1 is off-screen.
	var n := Vector2(screen.x / size.x * 2.0 - 1.0, screen.y / size.y * 2.0 - 1.0)
	var edge := maxf(absf(n.x), absf(n.y))
	var db := EDGE_DB * minf(edge, 1.0) * minf(edge, 1.0)
	if edge > 1.0:
		db += OFFSCREEN_DB_PER_SCREEN * (edge - 1.0) * 0.5
	return Vector2(clampf(n.x, -1.0, 1.0) * PAN_STRENGTH, db)


## The pan of the sound playing on pool slot `index` (for tests).
func pan_of(index: int) -> float:
	return _panners[index].pan


## The pool slot most recently started with `id`, or -1.
func last_slot(id: StringName) -> int:
	return _last_slot.get(id, -1)



func _play(id: StringName, volume_db: float, pan: float, pitch: float, variance: float) -> void:
	var stream: AudioStream = sfx.get(id)
	if stream == null:
		return
	for i in _players.size():
		var player := _players[i]
		if not player.playing:
			player.stream = stream
			player.volume_db = volume_db
			player.pitch_scale = pitch * randf_range(1.0 - variance, 1.0 + variance)
			_panners[i].pan = pan
			player.play()
			_last_slot[id] = i
			return


## A bus for pool slot `index`: a panner, sending to SFX (so the effects
## volume still applies).
func _pan_bus(index: int) -> StringName:
	var bus_name := StringName("SFX_Pan%d" % index)
	var bus := AudioServer.get_bus_index(bus_name)
	if bus == -1:
		AudioServer.add_bus()
		bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, bus_name)
		AudioServer.set_bus_send(bus, &"SFX")
		AudioServer.add_bus_effect(bus, AudioEffectPanner.new())
	_panners.append(AudioServer.get_bus_effect(bus, 0) as AudioEffectPanner)
	return bus_name


## A voice blip at `pitch` (1.0 = default). Each blip cuts off the previous one.
func play_blip(pitch: float = 1.0, volume_db: float = -10.0) -> void:
	_blip_player.pitch_scale = clampf(pitch, 0.25, 4.0)
	_blip_player.volume_db = volume_db
	_blip_player.play()
	blips_played += 1


## Crossfade to `track` (a MusicComposer track name; &"" for silence).
func play_music(track: StringName, fade: float = 1.2) -> void:
	if track == current_track:
		return
	current_track = track
	_music_mutex.lock()
	_wanted_track = track
	_music_mutex.unlock()
	_crossfade(fade)


func is_music_ready(track: StringName) -> bool:
	_music_mutex.lock()
	var found := _music.has(track)
	_music_mutex.unlock()
	return found


func _crossfade(fade: float) -> void:
	_music_mutex.lock()
	var stream: AudioStreamWAV = _music.get(current_track)
	_music_mutex.unlock()
	var outgoing := _music_a if _music_a.playing and _music_a.volume_db > -60.0 else _music_b
	var incoming := _music_b if outgoing == _music_a else _music_a
	if outgoing.playing:
		var fade_out := create_tween()
		fade_out.tween_property(outgoing, "volume_db", -80.0, fade)
		fade_out.tween_callback(outgoing.stop)
	if stream:
		incoming.stream = stream
		incoming.volume_db = -40.0
		incoming.play()
		create_tween().tween_property(incoming, "volume_db", MUSIC_DB, fade)


func _on_level_changed(level: Node) -> void:
	var track: Variant = level.get(&"music_track") if level else null
	play_music(StringName(track) if track is String or track is StringName else &"")
	var bed: Variant = level.get(&"ambience") if level else null
	play_ambience(StringName(bed) if bed is String or bed is StringName else &"")


## Loop a region's ambient bed ("" for silence). Carries on if it's already playing.
func play_ambience(id: StringName) -> void:
	var stream: AudioStream = ambience.get(id)
	if stream == null:
		_ambience_player.stop()
		return
	if _ambience_player.stream == stream and _ambience_player.playing:
		return
	_ambience_player.stream = stream
	_ambience_player.play()


func current_ambience() -> StringName:
	for id: StringName in ambience:
		if _ambience_player.playing and _ambience_player.stream == ambience[id]:
			return id
	return &""


## Background thread: render (or load from cache) every track.
func _render_music() -> void:
	DirAccess.make_dir_recursive_absolute(CACHE_DIR)
	_clear_old_cache()
	var left: Array = MusicComposer.track_names()
	while not left.is_empty():
		if _abort_render:
			return
		# Whatever's wanted now goes first (a level may be waiting on it).
		_music_mutex.lock()
		var wanted := _wanted_track
		_music_mutex.unlock()
		var track: StringName = wanted if wanted in left else left[0]
		left.erase(track)
		var path := "%s/%s_v%d.pcm" % [CACHE_DIR, track, MusicComposer.VERSION]
		var data: PackedByteArray
		if FileAccess.file_exists(path):
			data = FileAccess.get_file_as_bytes(path)
		else:
			data = ChipSynth.to_bytes(MusicComposer.render(track))
			var file := FileAccess.open(path, FileAccess.WRITE)
			if file:
				file.store_buffer(data)
		_on_track_rendered.call_deferred(track, data)


## Caches from older versions of the music are never read again.
func _clear_old_cache() -> void:
	var current := "_v%d.pcm" % MusicComposer.VERSION
	for file in DirAccess.get_files_at(CACHE_DIR):
		if file.ends_with(".pcm") and not file.ends_with(current):
			DirAccess.remove_absolute(CACHE_DIR.path_join(file))


func _on_track_rendered(track: StringName, data: PackedByteArray) -> void:
	_music_mutex.lock()
	_music[track] = ChipSynth.stream_from_bytes(data, true)
	_music_mutex.unlock()
	if track == current_track:
		_crossfade(0.8)


func _make_blip() -> AudioStreamWAV:
	var length := int(BLIP_RATE * BLIP_SECONDS)
	var data := PackedByteArray()
	data.resize(length * 2)
	for i in length:
		var t := float(i) / BLIP_RATE
		var envelope := 1.0 - float(i) / length
		var square := 1.0 if fmod(t * BLIP_HZ, 1.0) < 0.5 else -1.0
		data.encode_s16(i * 2, int(square * envelope * envelope * 0.3 * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = BLIP_RATE
	wav.stereo = false
	wav.data = data
	return wav

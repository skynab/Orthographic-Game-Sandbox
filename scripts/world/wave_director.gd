class_name WaveDirector
extends Node
## Runs a fixed list of enemy waves: announce, spawn at the spawn points
## farthest from the player, wait until all are dead, pause, repeat.

signal wave_started(number: int, total: int)
signal wave_cleared(number: int)
signal all_cleared

enum Phase { WAITING, FIGHTING, FINISHED, STOPPED }

@export var rusher_scene: PackedScene
@export var gunner_scene: PackedScene
## One entry per wave: x = rushers, y = gunners.
@export var waves: Array[Vector2i] = [Vector2i(3, 0), Vector2i(2, 2), Vector2i(4, 3)]
@export var brute_scene: PackedScene
@export var swarmer_scene: PackedScene
## Per wave, same order as `waves`: x = brutes, y = swarm packs (4 each).
@export var extras: Array[Vector2i] = []
@export var turret_scene: PackedScene
@export var mortar_scene: PackedScene
## Per wave, same order as `waves`: x = turrets, y = mortars.
@export var heavy: Array[Vector2i] = []
const SWARM_SIZE := 4
@export var start_delay := 1.5
## Off: waits for start() (a fight that begins on cue).
@export var autostart := true
@export var between_waves := 2.0
## Shown when the last wave falls.
@export var cleared_text := "ARENA CLEARED"
## Whether this arena can be fought again (the HUD offers E to restart).
@export var allow_rematch := true
## Where enemies are added (outside the NavigationRegion, so re-bakes ignore them).
@export var enemy_parent: Node3D
## Children (e.g. Marker3D) mark the spawn points.
@export var spawn_points: Node3D

## 1-based number of the current (or last) wave.
var wave := 0
var alive := 0
var phase := Phase.WAITING
## Latest announcement for the HUD, and a counter that bumps on each new one.
var banner := ""
var banner_serial := 0

var _timer := 0.0


func _ready() -> void:
	add_to_group("wave_director")
	_timer = start_delay
	if not autostart:
		phase = Phase.STOPPED


## Begin the first wave after start_delay (for autostart = false).
func start() -> void:
	if phase == Phase.STOPPED and wave == 0:
		_timer = start_delay
		phase = Phase.WAITING


func _process(delta: float) -> void:
	match phase:
		Phase.WAITING:
			_timer -= delta
			if _timer <= 0.0:
				_begin_wave()
		Phase.FIGHTING:
			if alive <= 0:
				_finish_wave()


func stop() -> void:
	phase = Phase.STOPPED


func is_finished() -> bool:
	return phase == Phase.FINISHED


func _begin_wave() -> void:
	wave += 1
	phase = Phase.FIGHTING
	AudioManager.play_sfx(&"wave_start", -3.0, 1.0, 0.0)
	_announce("WAVE %d / %d" % [wave, waves.size()])
	var counts := waves[wave - 1]
	var points := _spawn_points_by_distance()
	var index := 0
	for i in counts.x:
		_spawn(rusher_scene, points[index % points.size()], index)
		index += 1
	for i in counts.y:
		_spawn(gunner_scene, points[index % points.size()], index)
		index += 1
	var guns := heavy[wave - 1] if wave - 1 < heavy.size() else Vector2i.ZERO
	for i in guns.x:
		if turret_scene:
			_spawn(turret_scene, points[index % points.size()], index)
			index += 1
	for i in guns.y:
		if mortar_scene:
			_spawn(mortar_scene, points[index % points.size()], index)
			index += 1
	var more := extras[wave - 1] if wave - 1 < extras.size() else Vector2i.ZERO
	for i in more.x:
		if brute_scene:
			_spawn(brute_scene, points[index % points.size()], index)
			index += 1
	for pack in more.y:
		var point := points[index % points.size()]
		index += 1
		for k in SWARM_SIZE:
			if swarmer_scene:
				_spawn(swarmer_scene, point, k + 1)
	wave_started.emit(wave, waves.size())


func _finish_wave() -> void:
	wave_cleared.emit(wave)
	AudioManager.play_sfx(&"wave_clear", -3.0, 1.0, 0.0)
	if wave >= waves.size():
		phase = Phase.FINISHED
		_announce(cleared_text)
		all_cleared.emit()
	else:
		phase = Phase.WAITING
		_timer = between_waves
		_announce("WAVE %d CLEARED" % wave)


func _spawn(scene: PackedScene, point: Node3D, index: int) -> void:
	var enemy := scene.instantiate() as Enemy
	enemy_parent.add_child(enemy)
	# Spread enemies that share a point.
	var ring := Vector3(cos(index * 2.4), 0.0, sin(index * 2.4)) * (0.0 if index < 1 else 1.4)
	enemy.global_position = point.global_position + ring
	enemy.reset_physics_interpolation()
	enemy.defeated.connect(_on_enemy_defeated)
	alive += 1


func _on_enemy_defeated(_enemy: Enemy) -> void:
	alive -= 1


func _spawn_points_by_distance() -> Array[Node3D]:
	var points: Array[Node3D] = []
	for child in spawn_points.get_children():
		if child is Node3D:
			points.append(child)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player:
		points.sort_custom(func(a: Node3D, b: Node3D) -> bool:
			return a.global_position.distance_to(player.global_position) > b.global_position.distance_to(player.global_position))
	return points


func _announce(text: String) -> void:
	banner = text
	banner_serial += 1

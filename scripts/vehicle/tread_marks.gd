class_name TreadMarks
extends MultiMeshInstance3D
## The tracks the Crawler leaves behind it: flat strips on the ground, one per
## segment a wheel rolls, that fade out after a while (tread_marks.gdshader).
## A ring buffer of MultiMesh instances, so a long drive overwrites the oldest
## marks instead of growing. Each mark has its own lifetime and strength
## (scaling `lifetime` and the colour's alpha), so the ground can shape them,
## and a dust storm wears them all away faster (`storm_aging`). Vehicles share one per colour in their level
## (for_level(), via TreadLayer); it goes with the level.

const SHADER := preload("res://shaders/tread_marks.gdshader")
## The Crawler's tracks.
const CRAWLER_COLOR := Color(0.78, 0.13, 0.11, 0.85)
## Wrecker buggies' tracks: pale, so they read apart from the Crawler's.
const RAIDER_COLOR := Color(0.93, 0.89, 0.74, 0.85)
## The courier's boot prints, and the scuffs a dash leaves: darker than
## whatever floor they're on.
const FOOTPRINT_COLOR := Color(0.08, 0.06, 0.05, 0.6)
const SCUFF_COLOR := Color(0.1, 0.08, 0.06, 0.4)

enum Pattern { TREAD, BOOT }

## Most marks alive at once. At top speed both tracks lay about 80 a second,
## so this outlasts `lifetime`.
@export var capacity := 4096
@export var lifetime := 30.0
## How much faster marks age while a dust storm blows (RoadEvents).
@export var storm_aging := 4.0
## Height above the Crawler's floor, so marks sit on the roads, causeways and
## bridge decks too (all of them lower than this).
@export var lift := 0.14
## Shown even with "Tracks, prints" off in Options (the Wrecker trail).
var always_shown := false
## What each strip looks like (the shader's `pattern`).
@export var pattern := Pattern.TREAD:
	set(value):
		pattern = value
		_material.set_shader_parameter(&"pattern", int(value))

var color := CRAWLER_COLOR

var _material := ShaderMaterial.new()
## A copy of each mark's strip and custom data (birth time, life, strength):
## the MultiMesh's own data lives on the GPU side and can't be read back in a
## headless run.
var _strips: Array[Transform3D] = []
var _custom := PackedColorArray()
var _next := 0
var _count := 0
var _now := 0.0


func _ready() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = plane
	multimesh.instance_count = capacity
	multimesh.visible_instance_count = 0
	_strips.resize(capacity)
	_custom.resize(capacity)
	_material.shader = SHADER
	_material.set_shader_parameter(&"mark_color", color)
	_material.set_shader_parameter(&"lifetime", lifetime)
	_material.set_shader_parameter(&"pattern", int(pattern))
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Marks spread over the whole map: skip culling (and AABB upkeep).
	custom_aabb = AABB(Vector3(-2000, -50, -2000), Vector3(4000, 100, 4000))
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Draw one invisible strip from the start, so the renderer sets the marks up
	# now (while the level loads) instead of on the first footprint, which
	# cost a 40 ms frame. The first real mark takes its place.
	multimesh.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3(0.01, 1.0, 0.01)), Vector3(0, -40, 0)))
	multimesh.set_instance_custom_data(0, Color(0.0, 1.0, 0.0, 0.0))
	multimesh.visible_instance_count = 1
	Settings.changed.connect(_apply_settings)
	_apply_settings()


## The marks of `color` in `level` that fade after `fade_after` seconds, made
## the first time someone asks.
static func for_level(level: Node, track_color: Color, fade_after: float = 30.0) -> TreadMarks:
	for child in level.get_children():
		var marks := child as TreadMarks
		if marks and marks.color == track_color and marks.lifetime == fade_after and not marks.is_queued_for_deletion():
			return marks
	var made := TreadMarks.new()
	made.name = "TreadMarks"
	made.color = track_color
	made.lifetime = fade_after
	level.add_child(made)
	return made


## Options' "Tracks, prints" switches marks off (they keep being laid, unseen).
func _apply_settings() -> void:
	if not always_shown:
		visible = Settings.ground_marks


func _process(delta: float) -> void:
	_now += delta * aging_rate()
	_material.set_shader_parameter(&"now", _now)


## How fast marks age now: faster while a dust storm blows.
func aging_rate() -> float:
	var events := get_tree().get_first_node_in_group("road_events") as RoadEvents
	return storm_aging if events and events.storm_active() else 1.0


## Lay one strip `width` wide from `from` to `to` (on the ground under them).
## `strength` scales its alpha, `life` how long it lasts.
func add_segment(from: Vector3, to: Vector3, width: float, strength: float = 1.0, life: float = 1.0) -> void:
	var along := Vector3(to.x - from.x, 0.0, to.z - from.z)
	var length := along.length()
	if length < 0.01:
		return
	var dir := along / length
	var across := Vector3.UP.cross(dir)
	var basis := Basis(across * width, Vector3.UP, dir * length)
	var middle := (from + to) * 0.5 + Vector3.UP * lift
	var strip := Transform3D(basis, middle)
	multimesh.set_instance_transform(_next, strip)
	var custom := Color(_now, life, strength, 0.0)
	multimesh.set_instance_custom_data(_next, custom)
	_strips[_next] = strip
	_custom[_next] = custom
	_next = (_next + 1) % capacity
	if _count < capacity:
		_count += 1
		multimesh.visible_instance_count = maxi(_count, 1)


## How many marks have been laid and not yet overwritten (for tests).
func mark_count() -> int:
	return _count


## The `n`th newest mark's strip (0 = the newest): basis x across, z along.
func strip(n: int) -> Transform3D:
	return _strips[posmod(_next - 1 - n, capacity)]


## When the `n`th newest mark was laid, on the shader's `now` clock.
func born(n: int) -> float:
	return _custom[posmod(_next - 1 - n, capacity)].r


## The `n`th newest mark's lifetime, as a share of `lifetime`.
func life_scale(n: int) -> float:
	return _custom[posmod(_next - 1 - n, capacity)].g


## The `n`th newest mark's strength (its share of the colour's alpha).
func strength(n: int) -> float:
	return _custom[posmod(_next - 1 - n, capacity)].b


func now() -> float:
	return _now

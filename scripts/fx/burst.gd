class_name Burst
extends Node3D
## A burst of little flying boxes: hit sparks, shield clanks, scrap debris.
## Burst.spawn() adds one to the current level; it moves its pieces itself
## (velocity, gravity, shrinking) and frees itself when they're done. Pieces of
## a colour share one unshaded material.

static var _materials: Dictionary = {}

var _pieces: Array[MeshInstance3D] = []
var _velocities: Array[Vector3] = []
var _life := 0.4
var _age := 0.0
var _gravity := 18.0
var _size := 0.12


## Throw `count` pieces of `color` out from `at`, mostly upward and outward.
static func spawn(at: Vector3, color: Color, count: int = 6, speed: float = 5.0, size: float = 0.12,
		life: float = 0.35, gravity: float = 18.0) -> void:
	var level := SceneLoader.current_level
	if level == null or not level.is_inside_tree():
		return
	var burst := Burst.new()
	burst._life = life
	burst._gravity = gravity
	burst._size = size
	level.add_child(burst)
	burst.global_position = at
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * size
	for i in count:
		var piece := MeshInstance3D.new()
		piece.mesh = mesh
		piece.material_override = _material(color)
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		piece.rotation = Vector3(randf() * TAU, randf() * TAU, 0.0)
		burst.add_child(piece)
		burst._pieces.append(piece)
		var angle := randf() * TAU
		var out := Vector3(cos(angle), 0.0, sin(angle)) * randf_range(0.4, 1.0)
		burst._velocities.append((out + Vector3.UP * randf_range(0.6, 1.3)) * speed * randf_range(0.6, 1.0))


static func _material(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = color
		_materials[key] = material
	return _materials[key]


func _physics_process(delta: float) -> void:
	_age += delta
	var left := 1.0 - _age / _life
	if left <= 0.0:
		queue_free()
		return
	for i in _pieces.size():
		_velocities[i].y -= _gravity * delta
		var piece := _pieces[i]
		piece.position += _velocities[i] * delta
		if piece.position.y < -global_position.y + 0.05:
			piece.position.y = -global_position.y + 0.05  # rest on the ground
			_velocities[i] *= 0.5
			_velocities[i].y = 0.0
		piece.scale = Vector3.ONE * maxf(left, 0.05)
		piece.rotation.x += delta * 8.0

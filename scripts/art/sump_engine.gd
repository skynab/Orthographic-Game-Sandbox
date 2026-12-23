class_name SumpEngine
extends Node3D
## The Pump Station boss's body: a hulking pump machine built from boxes and
## cylinders at runtime. Faces -Z. `lift` (0..1) raises it for a slam, `glow`
## (0..1) brightens its core; the pistons pump with its speed.

var lift := 0.0
var glow := 0.3

var _body: Node3D
var _legs: Array[Node3D] = []
var _core: MeshInstance3D
var _core_material: StandardMaterial3D
var _owner_body: CharacterBody3D
var _time := 0.0


func _ready() -> void:
	var rust := Color(0.58, 0.34, 0.22)
	var iron := Color(0.3, 0.28, 0.32)
	_body = ToonMaterials.pivot(self, Vector3.ZERO, "Body")
	ToonMaterials.box(_body, Vector3(2.6, 1.3, 2.4), Vector3(0, 1.45, 0), rust)
	ToonMaterials.box(_body, Vector3(2.8, 0.3, 2.6), Vector3(0, 2.15, 0), iron)
	ToonMaterials.cylinder(_body, 0.9, 0.7, Vector3(0, 2.55, 0.2), iron.lightened(0.1), 10, 0.7)
	for x in [-0.8, 0.8]:
		ToonMaterials.cylinder(_body, 0.18, 1.4, Vector3(x, 3.0, 0.9), iron, 6)  # stacks
	for side in [-1.0, 1.0]:
		var arm := ToonMaterials.pivot(_body, Vector3(1.45 * side, 1.5, -0.6))
		ToonMaterials.box(arm, Vector3(0.5, 0.5, 1.4), Vector3(0, 0, -0.5), iron)
		ToonMaterials.box(arm, Vector3(0.7, 0.35, 0.5), Vector3(0, -0.15, -1.25), rust.darkened(0.2))
	_core_material = StandardMaterial3D.new()
	_core_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var core_mesh := BoxMesh.new()
	core_mesh.size = Vector3(1.0, 0.6, 0.1)
	_core = MeshInstance3D.new()
	_core.mesh = core_mesh
	_core.material_override = _core_material
	_core.position = Vector3(0, 1.5, -1.23)
	_body.add_child(_core)
	for corner in [Vector2(-1.0, -0.9), Vector2(1.0, -0.9), Vector2(-1.0, 0.9), Vector2(1.0, 0.9)]:
		var leg := ToonMaterials.pivot(self, Vector3(corner.x, 0.0, corner.y))
		ToonMaterials.cylinder(leg, 0.28, 1.0, Vector3(0, 0.5, 0), iron, 8)
		ToonMaterials.box(leg, Vector3(0.7, 0.16, 0.7), Vector3(0, 0.08, 0), iron.darkened(0.3))
		_legs.append(leg)
	var node := get_parent()
	while node and not node is CharacterBody3D:
		node = node.get_parent()
	_owner_body = node as CharacterBody3D


func _physics_process(delta: float) -> void:
	_time += delta
	var speed := Vector2(_owner_body.velocity.x, _owner_body.velocity.z).length() if _owner_body else 0.0
	_body.position.y = lerpf(_body.position.y, lift * 1.2 + sin(_time * 2.2) * 0.05, 1.0 - exp(-10.0 * delta))
	for i in _legs.size():
		_legs[i].scale.y = 1.0 + sin(_time * (3.0 + speed) + i * 1.6) * 0.12 + lift * 0.9
	var pulse := 0.5 + 0.5 * sin(_time * (4.0 + glow * 10.0))
	_core_material.albedo_color = Color(1.0, 0.45, 0.2).lerp(Color(1.0, 0.95, 0.6), clampf(glow * 0.6 + pulse * 0.4, 0.0, 1.0))

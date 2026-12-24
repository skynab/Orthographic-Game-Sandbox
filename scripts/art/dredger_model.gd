class_name DredgerModel
extends BossModel
## The Reach's boss: the Wreckers' dredger, a tracked salvage machine with a
## crane claw and a mud drum. Faces -Z. `arm_swing` (-1..1) swings the claw
## across the front; `lift` raises the boom; `glow` lights the cab lamp. The
## treads crawl with its speed.

var arm_swing := 0.0

var _body: Node3D
var _arm: Node3D
var _drum: Node3D
var _treads: Array[Node3D] = []
var _lamp_material: StandardMaterial3D
var _owner_body: CharacterBody3D
var _time := 0.0
var _crawl := 0.0


func _ready() -> void:
	var paint := Color(0.72, 0.56, 0.22)
	var rust := Color(0.52, 0.3, 0.2)
	var iron := Color(0.26, 0.25, 0.28)
	for side in [-1.0, 1.0]:
		var tread := ToonMaterials.pivot(self, Vector3(1.55 * side, 0.0, 0.0), "Tread")
		ToonMaterials.box(tread, Vector3(0.95, 0.95, 4.8), Vector3(0, 0.48, 0), iron)
		for k in 6:
			ToonMaterials.box(tread, Vector3(1.0, 0.12, 0.25), Vector3(0, 0.98, -2.1 + k * 0.84), iron.lightened(0.15))
		_treads.append(tread)
	_body = ToonMaterials.pivot(self, Vector3.ZERO, "Body")
	ToonMaterials.box(_body, Vector3(2.7, 1.1, 3.8), Vector3(0, 1.45, 0.1), paint)
	ToonMaterials.box(_body, Vector3(2.9, 0.18, 4.0), Vector3(0, 2.05, 0.1), rust)
	ToonMaterials.box(_body, Vector3(1.4, 1.2, 1.3), Vector3(-0.55, 2.7, 0.3), paint.darkened(0.15))  # cab
	ToonMaterials.box(_body, Vector3(1.2, 0.4, 0.06), Vector3(-0.55, 2.9, -0.36), Color(0.14, 0.16, 0.2))  # windows
	_lamp_material = StandardMaterial3D.new()
	_lamp_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var lamp_mesh := BoxMesh.new()
	lamp_mesh.size = Vector3(0.5, 0.3, 0.1)
	var lamp := MeshInstance3D.new()
	lamp.mesh = lamp_mesh
	lamp.material_override = _lamp_material
	lamp.position = Vector3(-0.55, 3.4, -0.3)
	_body.add_child(lamp)
	_drum = ToonMaterials.pivot(_body, Vector3(0.6, 2.75, 1.3), "Drum")
	var drum := ToonMaterials.cylinder(_drum, 0.75, 1.7, Vector3.ZERO, rust.darkened(0.1), 10)
	drum.rotation_degrees = Vector3(0, 0, 90)
	ToonMaterials.box(_body, Vector3(0.3, 1.4, 0.3), Vector3(1.0, 3.3, 1.9), iron)  # exhaust stack
	_arm = ToonMaterials.pivot(_body, Vector3(0, 2.2, -1.5), "Arm")
	ToonMaterials.box(_arm, Vector3(0.45, 0.45, 3.2), Vector3(0, 0, -1.5), paint.darkened(0.25))
	var claw := ToonMaterials.pivot(_arm, Vector3(0, -0.2, -3.1), "Claw")
	ToonMaterials.box(claw, Vector3(1.1, 0.4, 0.5), Vector3(0, 0, 0), iron)
	for x in [-0.45, 0.0, 0.45]:
		ToonMaterials.box(claw, Vector3(0.14, 0.7, 0.14), Vector3(x, -0.45, -0.15), iron.lightened(0.1), Vector3(-20, 0, 0))
	var node := get_parent()
	while node and not node is CharacterBody3D:
		node = node.get_parent()
	_owner_body = node as CharacterBody3D


func _physics_process(delta: float) -> void:
	_time += delta
	var speed := Vector2(_owner_body.velocity.x, _owner_body.velocity.z).length() if _owner_body else 0.0
	_crawl += speed * delta
	_body.position.y = lerpf(_body.position.y, lift * 0.6 + sin(_time * 1.8) * 0.04, 1.0 - exp(-10.0 * delta))
	for tread in _treads:
		tread.position.y = absf(sin(_crawl * 2.0)) * 0.03
	_arm.rotation.y = lerp_angle(_arm.rotation.y, arm_swing * 1.15, 1.0 - exp(-18.0 * delta))
	_arm.rotation.x = lerpf(_arm.rotation.x, lift * 0.7, 1.0 - exp(-10.0 * delta))
	_drum.rotation.x += delta * (0.6 + speed * 0.5)
	var pulse := 0.5 + 0.5 * sin(_time * (4.0 + glow * 10.0))
	_lamp_material.albedo_color = Color(1.0, 0.5, 0.2).lerp(Color(1.0, 0.95, 0.6), clampf(glow * 0.6 + pulse * 0.4, 0.0, 1.0))

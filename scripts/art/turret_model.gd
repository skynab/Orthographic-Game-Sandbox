class_name TurretModel
extends Node3D
## The scrap turret: a sandbagged base that stays put while the gun head turns
## (the enemy's Visual turns, so the base counter-rotates). Twin barrels face -Z
## and kick back on each shot; the eye glows with `windup` (0..1).

@export var body_color := Color(0.46, 0.44, 0.4)
@export var plate_color := Color(0.3, 0.29, 0.3)
@export var eye_color := Color(1.0, 0.32, 0.5)

var windup := 0.0

var _base: Node3D
var _head: Node3D
var _barrels: Node3D
var _eye: MeshInstance3D
var _kick := 0.0
var _time := 0.0


func _ready() -> void:
	_base = ToonMaterials.pivot(self, Vector3.ZERO, "Base")
	ToonMaterials.cylinder(_base, 0.75, 0.42, Vector3(0, 0.21, 0), Color(0.56, 0.5, 0.38), 8)  # sandbag ring
	ToonMaterials.cylinder(_base, 0.62, 0.1, Vector3(0, 0.47, 0), Color(0.48, 0.43, 0.33), 8)
	ToonMaterials.cylinder(_base, 0.16, 0.4, Vector3(0, 0.62, 0), plate_color, 6)  # post
	_head = ToonMaterials.pivot(self, Vector3(0, 0.86, 0), "Head")
	ToonMaterials.box(_head, Vector3(0.7, 0.38, 0.62), Vector3(0, 0.04, 0.05), body_color)
	ToonMaterials.box(_head, Vector3(0.76, 0.1, 0.5), Vector3(0, 0.27, 0.08), plate_color)  # top plate
	ToonMaterials.box(_head, Vector3(0.6, 0.3, 0.06), Vector3(0, 0.02, -0.27), plate_color)  # shield face
	_eye = ToonMaterials.box(_head, Vector3(0.22, 0.07, 0.04), Vector3(0, 0.12, -0.31), eye_color)
	_barrels = ToonMaterials.pivot(_head, Vector3(0, 0.0, -0.3), "Barrels")
	for side in [-1.0, 1.0]:
		ToonMaterials.box(_barrels, Vector3(0.1, 0.1, 0.7), Vector3(0.13 * side, 0.0, -0.32), Color(0.2, 0.19, 0.2))


func recoil() -> void:
	_kick = 1.0


func _physics_process(delta: float) -> void:
	_time += delta
	var visual := get_parent() as Node3D
	if visual:
		_base.rotation.y = -visual.rotation.y - rotation.y  # the base stays put
	_kick = move_toward(_kick, 0.0, delta * 8.0)
	_barrels.position.z = -0.3 + _kick * 0.14
	var glow := clampf(windup, 0.0, 1.0)
	_eye.scale = Vector3.ONE * (1.0 + glow * 0.6 + sin(_time * 20.0) * 0.15 * glow)
	_head.position.y = 0.86 + sin(_time * 1.5) * 0.01

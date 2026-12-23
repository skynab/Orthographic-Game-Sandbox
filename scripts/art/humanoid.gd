class_name Humanoid
extends Node3D
## A low-poly person built from boxes at runtime (no art files): boots, legs,
## coat, arms, head and one of a few hats, coloured per character. Faces -Z.
##
## It animates itself: legs and arms swing with the speed of the
## CharacterBody3D it belongs to (if any), with a little idle sway otherwise.
## Owners can raise the right arm with `attack_pose` (0..1) or `aiming`.

enum Hat { NONE, BRIM, CAP, HOOD, GOGGLES, HEADSET, BEANIE }

@export var coat_color := Color(0.78, 0.34, 0.28)
@export var pants_color := Color(0.24, 0.22, 0.26)
@export var skin_color := Color(0.86, 0.68, 0.54)
## Scarf and trim.
@export var accent_color := Color(0.95, 0.8, 0.42)
@export var hat := Hat.NONE
@export var hat_color := Color(0.32, 0.26, 0.22)
@export var scarf := false
@export var backpack := false
@export var rifle := false
@export var shield := false
@export var hammer := false

## Shield raised in front (when the model has one).
var guarding := false
## 0 = arm down, 1 = right arm thrust forward (melee).
var attack_pose := 0.0
## Right arm held out forward (gun).
var aiming := false

var _hips: Node3D
var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _torso: Node3D
var _scarf_tail: Node3D
var _body: CharacterBody3D
var _phase := 0.0
var _time := 0.0


func _ready() -> void:
	rebuild()
	var node := get_parent()
	while node and not node is CharacterBody3D:
		node = node.get_parent()
	_body = node as CharacterBody3D


func rebuild() -> void:
	for child in get_children():
		child.queue_free()
	_legs.clear()
	_arms.clear()
	var boots := pants_color.darkened(0.45)
	var coat_dark := coat_color.darkened(0.25)
	_hips = ToonMaterials.pivot(self, Vector3.ZERO, "Hips")
	for side in [-1.0, 1.0]:
		var leg := ToonMaterials.pivot(_hips, Vector3(0.12 * side, 0.82, 0.0))
		ToonMaterials.box(leg, Vector3(0.17, 0.72, 0.19), Vector3(0, -0.38, 0), pants_color)
		ToonMaterials.box(leg, Vector3(0.19, 0.12, 0.27), Vector3(0, -0.76, -0.04), boots)
		_legs.append(leg)
	_torso = ToonMaterials.pivot(_hips, Vector3.ZERO, "Torso")
	ToonMaterials.box(_torso, Vector3(0.52, 0.56, 0.32), Vector3(0, 1.18, 0), coat_color)
	ToonMaterials.box(_torso, Vector3(0.56, 0.34, 0.36), Vector3(0, 0.84, 0), coat_dark)  # coat skirt
	ToonMaterials.box(_torso, Vector3(0.54, 0.06, 0.34), Vector3(0, 0.97, 0), accent_color.darkened(0.3))  # belt
	for side in [-1.0, 1.0]:
		var arm := ToonMaterials.pivot(_torso, Vector3(0.33 * side, 1.42, 0.0))
		ToonMaterials.box(arm, Vector3(0.14, 0.5, 0.15), Vector3(0, -0.24, 0), coat_color)
		ToonMaterials.box(arm, Vector3(0.12, 0.12, 0.13), Vector3(0, -0.54, 0), skin_color)
		_arms.append(arm)
	var head := ToonMaterials.pivot(_torso, Vector3(0, 1.62, 0), "Head")
	ToonMaterials.box(head, Vector3(0.3, 0.3, 0.3), Vector3(0, 0.12, 0), skin_color)
	ToonMaterials.box(head, Vector3(0.2, 0.05, 0.02), Vector3(0, 0.15, -0.155), Color(0.1, 0.08, 0.1))
	_build_hat(head)
	if scarf:
		ToonMaterials.box(_torso, Vector3(0.36, 0.1, 0.36), Vector3(0, 1.5, 0), accent_color)
		_scarf_tail = ToonMaterials.pivot(_torso, Vector3(0.12, 1.5, 0.17))
		ToonMaterials.box(_scarf_tail, Vector3(0.11, 0.34, 0.05), Vector3(0, -0.16, 0), accent_color)
	if backpack:
		ToonMaterials.box(_torso, Vector3(0.38, 0.44, 0.2), Vector3(0, 1.2, 0.25), Color(0.38, 0.27, 0.2))
		ToonMaterials.box(_torso, Vector3(0.4, 0.12, 0.22), Vector3(0, 1.46, 0.25), Color(0.3, 0.33, 0.28))  # bedroll
	if rifle:
		ToonMaterials.box(_arms[1], Vector3(0.08, 0.1, 0.8), Vector3(0, -0.5, -0.3), Color(0.24, 0.22, 0.25))
	if shield:
		ToonMaterials.box(_arms[0], Vector3(0.62, 0.86, 0.1), Vector3(0.12, -0.38, -0.2), Color(0.46, 0.42, 0.36))
		ToonMaterials.box(_arms[0], Vector3(0.66, 0.08, 0.12), Vector3(0.12, -0.05, -0.2), Color(0.62, 0.36, 0.22))
	if hammer:
		ToonMaterials.box(_arms[1], Vector3(0.08, 0.08, 0.9), Vector3(0, -0.52, -0.35), Color(0.36, 0.26, 0.18))
		ToonMaterials.box(_arms[1], Vector3(0.36, 0.3, 0.3), Vector3(0, -0.52, -0.85), Color(0.3, 0.29, 0.32))


func _build_hat(head: Node3D) -> void:
	match hat:
		Hat.BRIM:
			ToonMaterials.box(head, Vector3(0.52, 0.04, 0.52), Vector3(0, 0.28, 0), hat_color)
			ToonMaterials.box(head, Vector3(0.3, 0.14, 0.3), Vector3(0, 0.36, 0), hat_color)
		Hat.CAP:
			ToonMaterials.box(head, Vector3(0.32, 0.1, 0.32), Vector3(0, 0.3, 0), hat_color)
			ToonMaterials.box(head, Vector3(0.28, 0.03, 0.16), Vector3(0, 0.26, -0.22), hat_color.darkened(0.2))
		Hat.HOOD:
			ToonMaterials.box(head, Vector3(0.36, 0.34, 0.36), Vector3(0, 0.16, 0.03), hat_color)
			ToonMaterials.box(head, Vector3(0.24, 0.12, 0.04), Vector3(0, 0.15, -0.165), Color(0.1, 0.08, 0.1))
		Hat.GOGGLES:
			ToonMaterials.box(head, Vector3(0.32, 0.06, 0.32), Vector3(0, 0.2, 0), hat_color)
			ToonMaterials.box(head, Vector3(0.24, 0.08, 0.04), Vector3(0, 0.22, -0.17), Color(0.55, 0.85, 0.9))
		Hat.HEADSET:
			ToonMaterials.box(head, Vector3(0.34, 0.04, 0.08), Vector3(0, 0.3, 0), hat_color)
			ToonMaterials.box(head, Vector3(0.05, 0.12, 0.1), Vector3(0.17, 0.12, 0), hat_color)
			ToonMaterials.box(head, Vector3(0.05, 0.12, 0.1), Vector3(-0.17, 0.12, 0), hat_color)
		Hat.BEANIE:
			ToonMaterials.box(head, Vector3(0.32, 0.14, 0.32), Vector3(0, 0.31, 0), hat_color)


func _physics_process(delta: float) -> void:
	_time += delta
	var speed := 0.0
	if _body:
		speed = Vector2(_body.velocity.x, _body.velocity.z).length()
	var stride := clampf(speed / 5.0, 0.0, 1.0)
	_phase += delta * (2.0 + speed * 1.7)
	var swing := sin(_phase) * 0.75 * stride
	_legs[0].rotation.x = swing
	_legs[1].rotation.x = -swing
	var left_arm := -swing * 0.8
	if shield and guarding:
		left_arm = 1.25
	_arms[0].rotation.x = lerp_angle(_arms[0].rotation.x, left_arm, 1.0 - exp(-18.0 * delta))
	var right_arm := swing * 0.8
	if aiming:
		right_arm = 1.5
	elif attack_pose > 0.0:
		right_arm = lerpf(right_arm, 1.7, attack_pose)
	_arms[1].rotation.x = lerp_angle(_arms[1].rotation.x, right_arm, 1.0 - exp(-25.0 * delta))
	_hips.position.y = absf(sin(_phase)) * 0.05 * stride
	_torso.rotation.x = -0.12 * stride  # lean into a run
	if _scarf_tail:
		_scarf_tail.rotation.x = lerpf(_scarf_tail.rotation.x, 0.3 + 0.9 * stride + sin(_time * 7.0) * 0.1 * stride, 1.0 - exp(-8.0 * delta))
	# Idle sway when standing.
	_torso.rotation.z = sin(_time * 1.6) * 0.02 * (1.0 - stride)

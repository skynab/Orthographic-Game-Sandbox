class_name ScrapHound
extends Node3D
## The Rusher's body: a four-legged scrap beast built from boxes at runtime,
## with a hinged jaw and spines. Faces -Z. Legs trot with its CharacterBody3D's
## speed; the jaw opens with `jaw_open` (0..1) while it winds up.

@export var hide_color := Color(0.42, 0.3, 0.56)
@export var plate_color := Color(0.3, 0.26, 0.34)
@export var eye_color := Color(1.0, 0.5, 0.22)

var jaw_open := 0.0

var _legs: Array[Node3D] = []
var _jaw: Node3D
var _spine: Node3D
var _body: CharacterBody3D
var _phase := 0.0
var _time := 0.0


func _ready() -> void:
	var torso := ToonMaterials.pivot(self, Vector3.ZERO, "Torso")
	ToonMaterials.box(torso, Vector3(0.8, 0.55, 1.15), Vector3(0, 0.72, 0.05), hide_color)
	ToonMaterials.box(torso, Vector3(0.86, 0.18, 0.7), Vector3(0, 1.02, 0.15), plate_color)  # back plate
	_spine = ToonMaterials.pivot(torso, Vector3(0, 1.1, 0.1), "Spines")
	for k in 3:
		ToonMaterials.box(_spine, Vector3(0.08, 0.24, 0.12), Vector3(0, 0.08, -0.25 + k * 0.25), plate_color.lightened(0.15), Vector3(-25, 0, 0))
	var head := ToonMaterials.pivot(torso, Vector3(0, 0.82, -0.62), "Head")
	ToonMaterials.box(head, Vector3(0.56, 0.4, 0.5), Vector3(0, 0.02, -0.12), hide_color.darkened(0.15))
	ToonMaterials.box(head, Vector3(0.44, 0.08, 0.06), Vector3(0, 0.1, -0.38), eye_color)
	_jaw = ToonMaterials.pivot(head, Vector3(0, -0.16, 0.0), "Jaw")
	ToonMaterials.box(_jaw, Vector3(0.5, 0.12, 0.46), Vector3(0, -0.04, -0.16), plate_color)
	for side in [-1.0, 1.0]:
		ToonMaterials.box(_jaw, Vector3(0.05, 0.1, 0.05), Vector3(0.16 * side, 0.06, -0.34), Color(0.9, 0.88, 0.8))  # fangs
	for corner in [Vector2(-0.3, -0.38), Vector2(0.3, -0.38), Vector2(-0.3, 0.42), Vector2(0.3, 0.42)]:
		var leg := ToonMaterials.pivot(torso, Vector3(corner.x, 0.55, corner.y))
		ToonMaterials.box(leg, Vector3(0.16, 0.5, 0.18), Vector3(0, -0.27, 0), hide_color.darkened(0.3))
		ToonMaterials.box(leg, Vector3(0.2, 0.08, 0.24), Vector3(0, -0.52, -0.03), plate_color.darkened(0.3))
		_legs.append(leg)
	var node := get_parent()
	while node and not node is CharacterBody3D:
		node = node.get_parent()
	_body = node as CharacterBody3D


func _physics_process(delta: float) -> void:
	_time += delta
	var speed := Vector2(_body.velocity.x, _body.velocity.z).length() if _body else 0.0
	var stride := clampf(speed / 5.0, 0.0, 1.0)
	_phase += delta * (3.0 + speed * 1.8)
	for i in _legs.size():
		# Diagonal pairs move together, like a trot.
		var offset := PI if i == 1 or i == 2 else 0.0
		_legs[i].rotation.x = sin(_phase + offset) * 0.7 * stride
	_jaw.rotation.x = lerpf(_jaw.rotation.x, jaw_open * 0.7 + sin(_time * 3.0) * 0.04, 1.0 - exp(-14.0 * delta))
	_spine.rotation.x = sin(_time * 2.0) * 0.06
	position.y = absf(sin(_phase)) * 0.05 * stride

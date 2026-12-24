class_name FreightBoard
extends Node3D
## A freight board at a hub: a post hung with contracts. Using it opens its
## conversation (freight.dlg), where you take contracts onto the Crawler's deck
## (Freight) or hand crates back. It builds its own model, collision and
## Interactable.

@export var hub := &"marrow_gate"
@export_file("*.dlg") var dialogue_file := "res://data/dialogue/freight.dlg"
@export var section := "board"

var interactable: Interactable


func _ready() -> void:
	add_to_group("freight_board")
	_build()
	interactable.interacted.connect(_on_interacted)


func _on_interacted(_by: Node) -> void:
	Freight.current_hub = hub
	Dialogue.start(dialogue_file, section, self)


func _build() -> void:
	var wood := Color(0.42, 0.3, 0.2)
	for x in [-0.8, 0.8]:
		ToonMaterials.box(self, Vector3(0.14, 2.1, 0.14), Vector3(x, 1.05, 0), wood.darkened(0.2))
	ToonMaterials.box(self, Vector3(1.9, 1.1, 0.1), Vector3(0, 1.45, 0), wood)
	ToonMaterials.box(self, Vector3(2.1, 0.12, 0.3), Vector3(0, 2.08, 0), wood.darkened(0.3))
	# Contracts pinned up, and the courier stripe.
	var papers := [[-0.55, 1.65, Color(0.86, 0.82, 0.7)], [-0.1, 1.55, Color(0.8, 0.76, 0.62)],
		[0.4, 1.7, Color(0.9, 0.86, 0.76)], [0.2, 1.2, Color(0.84, 0.8, 0.66)], [-0.45, 1.2, Color(0.9, 0.62, 0.3)]]
	for paper: Array in papers:
		ToonMaterials.box(self, Vector3(0.36, 0.42, 0.04), Vector3(paper[0], paper[1], 0.07), paper[2])
	ToonMaterials.box(self, Vector3(1.9, 0.1, 0.12), Vector3(0, 0.88, 0), Color(0.9, 0.55, 0.2))
	# Two crates waiting at its foot.
	ToonMaterials.box(self, Vector3(0.6, 0.5, 0.6), Vector3(1.4, 0.25, 0.4), Color(0.9, 0.55, 0.2), Vector3(0, 12, 0))
	ToonMaterials.box(self, Vector3(0.5, 0.4, 0.5), Vector3(1.35, 0.7, 0.35), Color(0.55, 0.42, 0.3), Vector3(0, -8, 0))
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.2, 2.2, 0.5)
	shape.shape = box
	shape.position = Vector3(0, 1.1, 0)
	body.add_child(shape)
	add_child(body)
	interactable = Interactable.new()
	interactable.name = "Interactable"
	interactable.prompt = "Freight board"
	interactable.prompt_height = 2.5
	var reach := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.6
	reach.shape = sphere
	reach.position = Vector3(0, 1.0, 0.6)
	interactable.add_child(reach)
	add_child(interactable)

extends StaticBody3D
## The Crawler, parked in a zone. Interact to drive off: back to the overworld,
## arriving at the SpawnPoint `overworld_spawn` (the stop you got out at).

@export_file("*.tscn") var overworld_scene := "res://scenes/world/overworld/overworld.tscn"
@export var overworld_spawn := ""

@onready var interactable: Interactable = $Interactable


func _ready() -> void:
	interactable.interacted.connect(_on_interacted)


func _on_interacted(_by: Node) -> void:
	SceneLoader.travel(overworld_scene, overworld_spawn)

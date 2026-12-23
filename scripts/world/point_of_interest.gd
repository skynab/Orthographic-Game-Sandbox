class_name PointOfInterest
extends Node3D
## A stop on the overworld. Drive up slowly and press interact to get out: you
## arrive at the SpawnPoint `zone_spawn` in `zone_scene`. The HUD labels stops
## on screen and points to them from the screen edge when they're off it.

@export var display_name := "Somewhere"
@export_file("*.tscn") var zone_scene := ""
@export var zone_spawn := "arrival"

@onready var interactable: Interactable = $Interactable


func _ready() -> void:
	add_to_group("poi")
	interactable.prompt = "Stop at %s" % display_name
	interactable.interacted.connect(_on_interacted)


func _on_interacted(_by: Node) -> void:
	if not zone_scene.is_empty():
		SceneLoader.travel(zone_scene, zone_spawn)

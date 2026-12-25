extends StaticBody3D
## The Crawler, parked in a zone. Interact to drive off: back to the overworld,
## arriving at the SpawnPoint `overworld_spawn` (the stop you got out at).

@export_file("*.tscn") var overworld_scene := "res://scenes/world/overworld/overworld.tscn"
@export var overworld_spawn := ""
## Go back to SceneLoader.return_point (where a road event pulled you over).
@export var use_return_point := false
## Crew members stand around the Crawler (off for fights: ambushes, the arena).
@export var show_crew := true

@onready var interactable: Interactable = $Interactable


func _ready() -> void:
	interactable.interacted.connect(_on_interacted)
	$CrewCamp.enabled = show_crew
	$Model/Body.add_child(FreightCrates.new())
	$Model.add_child(CrawlerPaint.new())
	$Model.add_child(CrawlerDamage.new())


func _on_interacted(_by: Node) -> void:
	if use_return_point and SceneLoader.return_point is Transform3D:
		var place: Transform3D = SceneLoader.return_point
		var map := SceneLoader.return_scene if SceneLoader.return_scene != "" else overworld_scene
		SceneLoader.return_point = null
		SceneLoader.return_scene = ""
		SceneLoader.travel(map, "", place)
	else:
		SceneLoader.travel(overworld_scene, overworld_spawn)

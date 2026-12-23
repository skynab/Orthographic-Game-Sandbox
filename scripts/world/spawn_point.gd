class_name SpawnPoint
extends Marker3D
## Where a traveller (the player or the Crawler) appears when a level is entered
## with this id (SceneLoader.travel(path, id)). The traveller faces this marker's
## -Z (the way the gizmo's blue arrow doesn't point).

@export var id := ""


func _ready() -> void:
	add_to_group("spawn_point")

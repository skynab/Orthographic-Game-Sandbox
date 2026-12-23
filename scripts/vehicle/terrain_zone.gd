class_name TerrainZone
extends Area3D
## Marks an area of the overworld as a ground type (see Terrain). Where zones
## overlap, the highest `zone_priority` wins; outside every zone the ground is dirt.

@export var terrain := &"road"
@export var zone_priority := 1


func _ready() -> void:
	monitoring = false
	monitorable = true
	collision_layer = Layers.TERRAIN
	collision_mask = 0

class_name Interactable
extends Area3D
## Something the player can use with the interact button. The player picks the
## nearest one in reach and the BarkLayer shows "[E] <prompt>" above it.

signal interacted(player: Player)

@export var prompt := "Talk"
## Where the prompt floats, above this node's origin.
@export var prompt_height := 2.0
@export var enabled := true


func _ready() -> void:
	monitoring = false
	monitorable = true
	collision_layer = Layers.INTERACTABLE
	collision_mask = 0


func interact(player: Player) -> void:
	if enabled:
		interacted.emit(player)


func prompt_position() -> Vector3:
	return global_position + Vector3.UP * prompt_height

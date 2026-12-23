extends Node
## Root of the game: owns the pixel viewport (world + camera) and the UI layer.
## Levels are swapped inside the viewport by SceneLoader.

@export var start_level: PackedScene


func _ready() -> void:
	if start_level:
		SceneLoader.change_level(start_level)

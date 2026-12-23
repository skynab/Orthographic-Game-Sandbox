extends Node
## Root of the game: owns the pixel viewport (world + camera) and the UI layer.
## Levels are swapped inside the viewport by SceneLoader. F2 cycles test levels.

@export var start_level: PackedScene
## Levels F2 cycles through (debug).
@export var debug_levels: Array[PackedScene] = []

var _level_index := 0


func _ready() -> void:
	if start_level:
		SceneLoader.change_level(start_level)
		_level_index = maxi(debug_levels.find(start_level), 0)


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("debug_next_level") and not debug_levels.is_empty():
		_level_index = (_level_index + 1) % debug_levels.size()
		SceneLoader.change_level.call_deferred(debug_levels[_level_index])

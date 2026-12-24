class_name Zone
extends Node3D
## A plain zone: sets its music, plays an ambient conversation the first time
## you arrive, and restarts at its entrance if you die (anything you've picked
## up or finished stays that way).

## Read by AudioManager on level load.
@export var music_track := &"station"
## Read by AudioManager on level load: the region's ambient bed.
@export var ambience := &"wind"
@export_file("*.dlg") var dialogue_file := "res://data/dialogue/side.dlg"
## Ambient section played on the first arrival ("" for none).
@export var arrival_section := ""


func _ready() -> void:
	var heard := StringName("heard_" + arrival_section)
	if not arrival_section.is_empty() and not GameState.is_flag_set(heard):
		GameState.set_flag(heard)
		get_tree().create_timer(1.0).timeout.connect(Dialogue.play_ambient.bind(dialogue_file, arrival_section))
	EventBus.player_died.connect(_on_player_died)


func _on_player_died() -> void:
	get_tree().create_timer(1.5).timeout.connect(func() -> void:
		SceneLoader.change_level_to_file.call_deferred(scene_file_path, "arrival"))

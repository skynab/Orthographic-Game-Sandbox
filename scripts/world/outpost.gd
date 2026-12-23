extends Node3D
## Marrow Gate outpost (greybox hub). Plays the Depot's radio call on the first
## visit; talk Tobin and Ilse into opening the gate, and the road beyond leads
## to the combat arena.

@export_file("*.dlg") var dialogue_file := "res://data/dialogue/outpost.dlg"
@export var radio_delay := 1.2
## Where the north road leads.
@export var road_scene: PackedScene

@onready var road_exit: Area3D = $RoadExit


func _ready() -> void:
	road_exit.body_entered.connect(_on_road_exit_entered)
	if not GameState.is_flag_set(&"heard_radio_intro"):
		get_tree().create_timer(radio_delay).timeout.connect(_play_radio)


func _play_radio() -> void:
	GameState.set_flag(&"heard_radio_intro")
	Dialogue.play_ambient(dialogue_file, "radio_intro")


func _on_road_exit_entered(body: Node3D) -> void:
	if body is Player and road_scene:
		SceneLoader.change_level.call_deferred(road_scene)

extends Node3D
## Marrow Gate outpost (greybox hub). Plays the Depot's radio call on the first
## visit. Talk Tobin and Ilse into opening the gate; the Crawler is parked on the
## road beyond it. Juno, the mechanic, refuels and patches the Crawler.

## Read by AudioManager on level load.
@export var music_track := &"hub"
## Read by AudioManager on level load: the region's ambient bed.
@export var ambience := &"wind"
@export_file("*.dlg") var dialogue_file := "res://data/dialogue/outpost.dlg"
@export var radio_delay := 1.2


func _ready() -> void:
	if not GameState.is_flag_set(&"heard_radio_intro"):
		get_tree().create_timer(radio_delay).timeout.connect(_play_radio)


func _play_radio() -> void:
	GameState.set_flag(&"heard_radio_intro")
	Dialogue.play_ambient(dialogue_file, "radio_intro")

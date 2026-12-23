extends Node3D
## The overworld, at map scale: drive the Crawler between stops. The camera
## zooms out here (camera_pixels_per_unit), and the Depot radios a warning the
## first time fuel runs low after each fill-up.

## Read by PixelCamera on level load.
@export var camera_pixels_per_unit := 12.0
@export var camera_follow_speed := 5.0
@export_file("*.dlg") var dialogue_file := "res://data/dialogue/road.dlg"
## Fraction of a full tank that triggers the warning.
@export var low_fuel_fraction := 0.25

var _warned_low_fuel := false


func _physics_process(_delta: float) -> void:
	var fraction := GameState.crawler_fuel / GameState.crawler_max_fuel
	if fraction > low_fuel_fraction * 2.0:
		_warned_low_fuel = false
	elif fraction < low_fuel_fraction and not _warned_low_fuel and not Dialogue.is_ambient_playing():
		_warned_low_fuel = true
		Dialogue.play_ambient(dialogue_file, "low_fuel" if fraction > 0.0 else "out_of_fuel")

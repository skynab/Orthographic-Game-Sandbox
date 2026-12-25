extends Node3D
## The overworld, at map scale: drive the Crawler between stops. The camera
## zooms out here (camera_pixels_per_unit). The Depot radios a warning the
## first time fuel runs low after each fill-up, and crew members chat now and
## then while you drive (sections named "crew_<id>_<n>" in the road dialogue,
## each played once). Day turns to night as you drive (DayCycle).
## Once Rook's toll is settled (paid, talked down or beaten), the pass north of
## the Cut opens to the Ashway (flag "ashway_open").

## Read by AudioManager on level load.
@export var music_track := &"road"
## Read by AudioManager on level load: the region's ambient bed.
@export var ambience := &"wind"
## Shown on the pause menu's map.
@export var region_name := "The Dustway"
## Read by PixelCamera on level load.
@export var camera_pixels_per_unit := 12.0
@export var camera_follow_speed := 5.0
@export_file("*.dlg") var dialogue_file := "res://data/dialogue/road.dlg"
## Fraction of a full tank that triggers the warning.
@export var low_fuel_fraction := 0.25
## Fraction of a full hull that triggers its warning (section "low_hull": the
## Crawler's smoking by then, see CrawlerDamage).
@export var low_hull_fraction := 0.25
## Metres driven between crew chatter.
@export var chatter_every := 220.0

var _warned_low_fuel := false
var _warned_low_hull := false
var _driven := 0.0


func _ready() -> void:
	add_child(DayCycle.new())
	if not GameState.is_flag_set(&"ashway_open") and (GameState.is_flag_set(&"rook_paid") or GameState.is_flag_set(&"rook_gone")):
		GameState.set_flag(&"ashway_open")


func _physics_process(delta: float) -> void:
	var fraction := GameState.crawler_fuel / GameState.crawler_max_fuel
	if fraction > low_fuel_fraction * 2.0:
		_warned_low_fuel = false
	elif fraction < low_fuel_fraction and not _warned_low_fuel and not Dialogue.is_ambient_playing():
		_warned_low_fuel = true
		Dialogue.play_ambient(dialogue_file, "low_fuel" if fraction > 0.0 else "out_of_fuel")

	var hull := GameState.crawler_hull / maxf(GameState.crawler_max_hull, 1.0)
	if hull > low_hull_fraction * 2.0:
		_warned_low_hull = false
	elif hull <= low_hull_fraction and hull > 0.0 and not _warned_low_hull and not Dialogue.is_ambient_playing():
		_warned_low_hull = true
		Dialogue.play_ambient(dialogue_file, "low_hull")

	var crawler := get_tree().get_first_node_in_group("crawler") as Crawler
	if crawler:
		_driven += crawler.speed() * delta
	if _driven >= chatter_every and not Dialogue.is_ambient_playing() and not Dialogue.is_active:
		_driven = 0.0
		_play_crew_chatter()


func _play_crew_chatter() -> void:
	var sections := Dialogue.get_dialogue(dialogue_file).sections.keys()
	sections.sort()
	for member in GameState.crew:
		for section: String in sections:
			var heard := StringName("heard_" + section)
			if section.begins_with("crew_%s_" % member) and not GameState.is_flag_set(heard):
				GameState.set_flag(heard)
				Dialogue.play_ambient(dialogue_file, section)
				return

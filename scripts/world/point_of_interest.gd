class_name PointOfInterest
extends Node3D
## A stop on the overworld. Drive up slowly and press interact to get out: you
## arrive at the SpawnPoint `zone_spawn` in `zone_scene`. A stop with no zone
## can start a conversation instead (`section`), for something seen from the
## Crawler. The HUD labels stops on screen and points to them from the screen
## edge when they're off it.

@export var display_name := "Somewhere"
@export_file("*.tscn") var zone_scene := ""
@export var zone_spawn := "arrival"
## Only on the map once this flag is set (e.g. a side job told you where it is).
@export var appear_flag := &""
## Off the map again once this flag is set (done with it).
@export var gone_flag := &""
## Replaces "Stop at <name>" (e.g. "Cross into the Drowned Reach").
@export var prompt_text := ""
## The SpawnPoint (on this map) where the Crawler waits after this stop: where
## you come back out, and where fast travel puts you. "" = no fast travel here.
@export var exit_spawn := ""
## With no zone: the conversation stopping here starts.
@export_file("*.dlg") var dialogue_file := ""
@export var section := ""

@onready var interactable: Interactable = $Interactable
## A lamp that comes on at night (DayCycle), so stops can be found in the dark.
var lamp: OmniLight3D


func _ready() -> void:
	interactable.prompt = prompt_text if prompt_text != "" else "Stop at %s" % display_name
	interactable.interacted.connect(_on_interacted)
	EventBus.flag_changed.connect(func(_flag: StringName, _value: Variant) -> void: _update_presence())
	_update_presence()
	_visit_if_here.call_deferred()
	lamp = OmniLight3D.new()
	lamp.name = "NightLamp"
	lamp.position = Vector3(0, 3.0, 0)
	lamp.light_color = Color(1.0, 0.78, 0.45)
	lamp.omni_range = 9.0
	lamp.omni_attenuation = 0.0  # no 1/d falloff, or the toon bands never light
	lamp.shadow_enabled = false
	add_child(lamp)
	_update_lamp()


func _process(_delta: float) -> void:
	_update_lamp()


func _update_lamp() -> void:
	var dark := DayCycle.darkness()
	lamp.visible = visible and dark > 0.05
	lamp.light_energy = 1.6 * dark


## Stopped here (or set off from here) at least once: fast travel offers it.
func is_visited() -> bool:
	return exit_spawn != "" and GameState.is_flag_set(StringName("visited_" + exit_spawn))


func visit() -> void:
	if exit_spawn != "" and not is_visited():
		GameState.set_flag(StringName("visited_" + exit_spawn))


## Arriving on the map at this stop (driving out of its zone) counts as a visit.
func _visit_if_here() -> void:
	await get_tree().physics_frame
	var crawler := get_tree().get_first_node_in_group("crawler") as Node3D
	if visible and crawler and crawler.global_position.distance_to(global_position) < 14.0:
		visit()


## On the map now (its flags allow it).
func is_present() -> bool:
	return is_present_for(appear_flag, gone_flag)


static func is_present_for(appear: StringName, gone: StringName) -> bool:
	return (appear == &"" or GameState.is_flag_set(appear)) and (gone == &"" or not GameState.is_flag_set(gone))


func _update_presence() -> void:
	var present := is_present()
	visible = present
	interactable.enabled = present
	if present:
		add_to_group("poi")
	elif is_in_group("poi"):
		remove_from_group("poi")


func _on_interacted(_by: Node) -> void:
	visit()
	if exit_spawn != "":
		Freight.deliver_at(StringName(exit_spawn))
	if not zone_scene.is_empty():
		SceneLoader.travel(zone_scene, zone_spawn)
	elif not section.is_empty():
		Dialogue.start(dialogue_file, section, self)

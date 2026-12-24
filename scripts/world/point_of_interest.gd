class_name PointOfInterest
extends Node3D
## A stop on the overworld. Drive up slowly and press interact to get out: you
## arrive at the SpawnPoint `zone_spawn` in `zone_scene`. The HUD labels stops
## on screen and points to them from the screen edge when they're off it.

@export var display_name := "Somewhere"
@export_file("*.tscn") var zone_scene := ""
@export var zone_spawn := "arrival"
## Only on the map once this flag is set (e.g. a side job told you where it is).
@export var appear_flag := &""
## Replaces "Stop at <name>" (e.g. "Cross into the Drowned Reach").
@export var prompt_text := ""

@onready var interactable: Interactable = $Interactable


func _ready() -> void:
	interactable.prompt = prompt_text if prompt_text != "" else "Stop at %s" % display_name
	interactable.interacted.connect(_on_interacted)
	EventBus.flag_changed.connect(func(_flag: StringName, _value: Variant) -> void: _update_presence())
	_update_presence()


func _update_presence() -> void:
	var present := appear_flag == &"" or GameState.is_flag_set(appear_flag)
	visible = present
	interactable.enabled = present
	if present:
		add_to_group("poi")
	elif is_in_group("poi"):
		remove_from_group("poi")


func _on_interacted(_by: Node) -> void:
	if not zone_scene.is_empty():
		SceneLoader.travel(zone_scene, zone_spawn)

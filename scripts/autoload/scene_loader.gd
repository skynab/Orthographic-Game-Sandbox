extends Node
## Swaps the current level inside the pixel viewport (the node in group
## "level_root"), and places the traveller (player or Crawler, group
## "spawn_target") at a SpawnPoint when an arrival id is given, or at an exact
## Transform3D (when loading a save). travel() wraps a swap in a fade to black
## and back, then announces EventBus.arrived (which autosaves).

const FADE_TIME := 0.3

var current_level: Node
## True while travel() is fading out, swapping, and fading in.
var is_traveling := false
## Where to put the Crawler when coming back from a detour (set by RoadEvents),
## and which map to put it on.
var return_point: Variant = null
var return_scene := ""

var _fade: ColorRect


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0.03, 0.02, 0.05, 0.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)


func change_level(scene: PackedScene, spawn_id: String = "", place: Variant = null) -> Node:
	var root := get_tree().get_first_node_in_group("level_root")
	if root == null:
		push_error("SceneLoader: no node in group 'level_root'.")
		return null
	Dialogue.abort()
	# Detach right away so the old level's nodes leave their groups this frame.
	for child in root.get_children():
		root.remove_child(child)
		child.queue_free()
	GameFeel.reset()
	current_level = scene.instantiate()
	root.add_child(current_level)
	if place is Transform3D:
		var traveller := get_tree().get_first_node_in_group("spawn_target")
		if traveller and traveller.has_method("arrive_at"):
			traveller.arrive_at(place)
	elif not spawn_id.is_empty():
		_place_traveller(spawn_id)
	EventBus.level_changed.emit(current_level)
	return current_level


func change_level_to_file(path: String, spawn_id: String = "", place: Variant = null) -> Node:
	var scene := load(path) as PackedScene
	if scene == null:
		push_error("SceneLoader: could not load level '%s'." % path)
		return null
	return change_level(scene, spawn_id, place)


## Remove the current level (back to an empty world, e.g. for the title screen).
func unload_level() -> void:
	Dialogue.abort()
	var root := get_tree().get_first_node_in_group("level_root")
	if root:
		for child in root.get_children():
			root.remove_child(child)
			child.queue_free()
	current_level = null
	EventBus.level_changed.emit(null)


## Fade out, load the level at `path`, arrive at `spawn_id`, fade back in.
func travel(path: String, spawn_id: String = "", place: Variant = null) -> void:
	if is_traveling:
		return
	is_traveling = true
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 1.0, FADE_TIME)
	await tween.finished
	change_level_to_file(path, spawn_id, place)
	tween = create_tween()
	tween.tween_property(_fade, "color:a", 0.0, FADE_TIME)
	await tween.finished
	is_traveling = false
	EventBus.arrived.emit(current_level)


func fade_alpha() -> float:
	return _fade.color.a


func _place_traveller(spawn_id: String) -> void:
	var traveller := get_tree().get_first_node_in_group("spawn_target")
	for point in get_tree().get_nodes_in_group("spawn_point"):
		var spawn := point as SpawnPoint
		if spawn and spawn.id == spawn_id:
			if traveller and traveller.has_method("arrive_at"):
				traveller.arrive_at(spawn.global_transform)
			return
	push_warning("SceneLoader: no SpawnPoint with id '%s' in %s" % [spawn_id, current_level.name])

extends Node
## Swaps the current level inside the pixel viewport (the node in group "level_root").
## Phase 4 adds async loading, fade transitions and spawn-point IDs.

var current_level: Node


func change_level(scene: PackedScene) -> Node:
	var root := get_tree().get_first_node_in_group("level_root")
	if root == null:
		push_error("SceneLoader: no node in group 'level_root'.")
		return null
	# Detach right away so the old level's nodes leave their groups this frame.
	for child in root.get_children():
		root.remove_child(child)
		child.queue_free()
	GameFeel.reset()
	current_level = scene.instantiate()
	root.add_child(current_level)
	EventBus.level_changed.emit(current_level)
	return current_level


func change_level_to_file(path: String) -> Node:
	var scene := load(path) as PackedScene
	if scene == null:
		push_error("SceneLoader: could not load level '%s'." % path)
		return null
	return change_level(scene)

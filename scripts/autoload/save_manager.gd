extends Node
## Saves the whole game to JSON under user://saves/ (JSON, not .tres, so a save
## file can never carry executable script resources):
## - GameState (flags, scrap, items, quests, crew, upgrades, Crawler, player)
## - where you are: the level, plus the player's or Crawler's exact position
##   and facing. Transient things (enemies, a wave in progress) start over.
## Autosaves whenever SceneLoader.travel() arrives somewhere. Main also saves
## when the window is closed.

const SAVE_DIR := "user://saves"
const VERSION := 1

signal saved(slot: int)
signal loaded(slot: int)


func _ready() -> void:
	EventBus.arrived.connect(func(_level: Node) -> void: save_game())


func save_game(slot: int = 0) -> Error:
	var location := _location()
	if location.is_empty():
		return ERR_UNAVAILABLE  # nothing loaded (title screen)
	var data := {
		"version": VERSION,
		"saved_at": Time.get_datetime_string_from_system(false, true),
		"state": GameState.to_dict(),
		"location": location,
	}
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var file := FileAccess.open(_slot_path(slot), FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	saved.emit(slot)
	return OK


## Restore GameState and put you back exactly where you were.
func load_game(slot: int = 0) -> Error:
	var data := read_save(slot)
	if data.is_empty():
		return ERR_FILE_NOT_FOUND
	GameState.from_dict(data.get("state", {}))
	var location: Dictionary = data.get("location", {})
	var place: Variant = null
	var position: Array = location.get("position", [])
	if position.size() == 3:
		var origin := Vector3(position[0], position[1], position[2])
		place = Transform3D(Basis(Vector3.UP, float(location.get("yaw", 0.0))), origin)
	if SceneLoader.change_level_to_file(location.get("level", ""), "", place) == null:
		return ERR_FILE_CORRUPT
	loaded.emit(slot)
	return OK


func has_save(slot: int = 0) -> bool:
	return FileAccess.file_exists(_slot_path(slot))


## The parsed save file, or {} if there isn't a valid one.
func read_save(slot: int = 0) -> Dictionary:
	if not has_save(slot):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(_slot_path(slot)))
	return data if data is Dictionary else {}


func delete_save(slot: int = 0) -> void:
	if has_save(slot):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_slot_path(slot)))


func _location() -> Dictionary:
	var level := SceneLoader.current_level
	if level == null or level.scene_file_path.is_empty():
		return {}
	var location := {"level": level.scene_file_path, "level_name": String(level.name)}
	var traveller := get_tree().get_first_node_in_group("spawn_target") as Node3D
	if traveller and traveller.has_method("facing_yaw"):
		var at := traveller.global_position
		location["position"] = [at.x, at.y, at.z]
		location["yaw"] = traveller.facing_yaw()
	return location


func _slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [SAVE_DIR, slot]

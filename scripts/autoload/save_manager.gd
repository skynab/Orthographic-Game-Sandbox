extends Node
## Saves the whole game to JSON under user://saves/ (JSON, not .tres, so a save
## file can never carry executable script resources):
## - GameState (flags, scrap, items, quests, crew, upgrades, Crawler, player)
## - where you are: the level, plus the player's or Crawler's exact position
##   and facing. Transient things (enemies, a wave in progress) start over.
## Autosaves whenever SceneLoader.travel() arrives somewhere. Main also saves
## when the window is closed. There are SLOTS save slots; everything saves to
## and loads from `current_slot` unless a slot is given.
## A test run (a scene under res://tests/) saves under user://test_saves
## instead, so running the tests never touches the player's own games.

const SAVE_DIR := "user://saves"
const TEST_SAVE_DIR := "user://test_saves"
const VERSION := 1
const SLOTS := 3

## The slot this game saves into (picked on the title screen).
var current_slot := 0
## Where saves go: SAVE_DIR, or TEST_SAVE_DIR in a test run.
var save_dir := SAVE_DIR

signal saved(slot: int)
signal loaded(slot: int)


## Running one of the test scenes (res://tests/...), not the game.
static func is_test_run() -> bool:
	for arg in OS.get_cmdline_args():
		if arg.begins_with("res://tests/"):
			return true
	return false


func _ready() -> void:
	if is_test_run():
		save_dir = TEST_SAVE_DIR
	EventBus.arrived.connect(func(_level: Node) -> void: save_game())


func save_game(slot: int = -1) -> Error:
	var location := _location()
	if location.is_empty():
		return ERR_UNAVAILABLE  # nothing loaded (title screen)
	var data := {
		"version": VERSION,
		"saved_at": Time.get_datetime_string_from_system(false, true),
		"state": GameState.to_dict(),
		"location": location,
	}
	DirAccess.make_dir_recursive_absolute(save_dir)
	var file := FileAccess.open(_slot_path(slot), FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	saved.emit(current_slot if slot < 0 else slot)
	return OK


## Restore GameState and put you back exactly where you were.
func load_game(slot: int = -1) -> Error:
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
	if slot >= 0:
		current_slot = slot
	loaded.emit(current_slot)
	return OK


func has_save(slot: int = -1) -> bool:
	return FileAccess.file_exists(_slot_path(slot))


## The parsed save file, or {} if there isn't a valid one.
func read_save(slot: int = -1) -> Dictionary:
	if not has_save(slot):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(_slot_path(slot)))
	return data if data is Dictionary else {}


func delete_save(slot: int = -1) -> void:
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


## The slot with the newest save, or -1 if there are none.
func latest_slot() -> int:
	var best := -1
	var best_time := ""
	for slot in SLOTS:
		var stamp: String = read_save(slot).get("saved_at", "")
		if stamp != "" and stamp > best_time:
			best_time = stamp
			best = slot
	return best


## One line describing a slot: where, how long, any ending; or "Empty".
func summary(slot: int) -> String:
	var data := read_save(slot)
	if data.is_empty():
		return "Empty"
	var place: String = data.get("location", {}).get("level_name", "")
	var minutes := roundi(float(data.get("state", {}).get("play_time", 0.0)) / 60.0)
	var text := "%s, %d min" % [place.capitalize(), minutes]
	var flags: Dictionary = data.get("state", {}).get("flags", {})
	for id: StringName in GameState.ENDINGS:
		if flags.get("ending_" + String(id), false):
			text += ", ending: %s" % String(GameState.ENDINGS[id]).capitalize()
	return text


func _slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [save_dir, current_slot if slot < 0 else slot]

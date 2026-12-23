extends Node
## Writes GameState to JSON under user://saves/. JSON (not .tres) so a save file
## can never carry executable script resources.

const SAVE_DIR := "user://saves"


func save_game(slot: int = 0) -> Error:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var file := FileAccess.open(_slot_path(slot), FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(GameState.to_dict(), "\t"))
	return OK


func load_game(slot: int = 0) -> Error:
	if not has_save(slot):
		return ERR_FILE_NOT_FOUND
	var text := FileAccess.get_file_as_string(_slot_path(slot))
	var data: Variant = JSON.parse_string(text)
	if not data is Dictionary:
		return ERR_PARSE_ERROR
	GameState.from_dict(data)
	return OK


func has_save(slot: int = 0) -> bool:
	return FileAccess.file_exists(_slot_path(slot))


func _slot_path(slot: int) -> String:
	return "%s/slot_%d.json" % [SAVE_DIR, slot]

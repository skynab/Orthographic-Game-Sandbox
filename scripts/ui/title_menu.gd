extends Control
## The title screen: Continue (when there's a save), New Game, Quit. Main
## listens to the signals and does the work.

signal continue_requested
signal new_game_requested
signal options_requested
signal quit_requested

var _menu: MenuList
var _info: Label
var _actions: Array[StringName] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	visible = false


func open() -> void:
	visible = true
	var labels := PackedStringArray()
	_actions.clear()
	if SaveManager.has_save():
		labels.append("Continue")
		_actions.append(&"continue")
	labels.append("New game")
	_actions.append(&"new")
	labels.append("Options")
	_actions.append(&"options")
	labels.append("Quit")
	_actions.append(&"quit")
	_menu.selected = 0
	_menu.set_items(labels)
	_info.text = _save_summary()


func close() -> void:
	visible = false


## Hide or show the menu while a screen on top (Options) takes input.
func set_active(on: bool) -> void:
	_menu.active = on
	_menu.lock()


func _on_chosen(index: int) -> void:
	match _actions[index]:
		&"continue":
			continue_requested.emit()
		&"new":
			new_game_requested.emit()
		&"options":
			options_requested.emit()
		&"quit":
			quit_requested.emit()


func _save_summary() -> String:
	var data := SaveManager.read_save()
	if data.is_empty():
		return ""
	var place: String = data.get("location", {}).get("level_name", "")
	var minutes := roundi(float(data.get("state", {}).get("play_time", 0.0)) / 60.0)
	var summary := "Saved game: %s, %d min played" % [place.capitalize(), minutes]
	var flags: Dictionary = data.get("state", {}).get("flags", {})
	for id: StringName in GameState.ENDINGS:
		if flags.get("ending_" + String(id), false):
			summary += "\nEnding reached: %s" % String(GameState.ENDINGS[id]).capitalize()
	return summary


func _build() -> void:
	var background := ColorRect.new()
	background.color = Color(0.07, 0.05, 0.08)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var title := DialogStyle.label(40, Color(0.98, 0.84, 0.42))
	title.text = "ASHWAY"
	title.position = Vector2(60, 90)
	add_child(title)
	var tagline := DialogStyle.label(11, DialogStyle.DIM_TEXT)
	tagline.text = "A courier, a crawler, and a long road north."
	tagline.position = Vector2(64, 142)
	add_child(tagline)
	_menu = MenuList.new()
	_menu.position = Vector2(60, 180)
	_menu.custom_minimum_size = Vector2(180, 0)
	_menu.chosen.connect(_on_chosen)
	add_child(_menu)
	_info = DialogStyle.label(9, DialogStyle.DIM_TEXT)
	_info.position = Vector2(64, 300)
	add_child(_info)

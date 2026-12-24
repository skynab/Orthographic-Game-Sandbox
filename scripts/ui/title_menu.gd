extends Control
## The title screen: Continue (the newest save), New game and Load (each opens
## a list of the save slots), Options, Quit. Main listens to the signals and
## does the work.

signal continue_requested
signal new_game_requested(slot: int)
signal load_requested(slot: int)
signal options_requested
signal quit_requested

var _menu: MenuList
var _info: Label
var _actions: Array[StringName] = []
## "" for the main list, or "new" / "load" while the slots are listed.
var picking := ""
var _confirm_slot := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	visible = false


func open() -> void:
	visible = true
	picking = ""
	_confirm_slot = -1
	var labels := PackedStringArray()
	_actions.clear()
	var any_save := SaveManager.latest_slot() >= 0
	if any_save:
		labels.append("Continue")
		_actions.append(&"continue")
	labels.append("New game")
	_actions.append(&"new")
	if any_save:
		labels.append("Load")
		_actions.append(&"load")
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


## List the slots (to start a new game in, or to load).
func show_slots(mode: String) -> void:
	picking = mode
	_confirm_slot = -1
	_refresh_slots()
	_menu.selected = 0
	_menu.select(0)


func _refresh_slots() -> void:
	var labels := PackedStringArray()
	_actions.clear()
	for slot in SaveManager.SLOTS:
		var used := SaveManager.has_save(slot)
		if picking == "load" and not used:
			continue
		var line := "Slot %d: %s" % [slot + 1, SaveManager.summary(slot)]
		if picking == "new" and slot == _confirm_slot:
			line = "Slot %d: overwrite? Choose again" % (slot + 1)
		labels.append(line)
		_actions.append(StringName("slot_%d" % slot))
	labels.append("Back")
	_actions.append(&"back")
	var keep := _menu.selected
	_menu.set_items(labels)
	_menu.select(keep)
	_info.text = ""


func _on_chosen(index: int) -> void:
	var action := String(_actions[index])
	if action.begins_with("slot_"):
		var slot := int(action.trim_prefix("slot_"))
		if picking == "load":
			load_requested.emit(slot)
		elif SaveManager.has_save(slot) and _confirm_slot != slot:
			_confirm_slot = slot  # a used slot takes a second press
			_refresh_slots()
		else:
			new_game_requested.emit(slot)
		return
	match _actions[index]:
		&"back":
			open()
		&"continue":
			continue_requested.emit()
		&"new":
			show_slots("new")
		&"load":
			show_slots("load")
		&"options":
			options_requested.emit()
		&"quit":
			quit_requested.emit()


func _process(_delta: float) -> void:
	if visible and picking != "" and _menu.active and Input.is_action_just_pressed("ui_cancel"):
		open()


func _save_summary() -> String:
	var latest := SaveManager.latest_slot()
	if latest < 0:
		return ""
	var data := SaveManager.read_save(latest)
	if data.is_empty():
		return ""
	var place: String = data.get("location", {}).get("level_name", "")
	var minutes := roundi(float(data.get("state", {}).get("play_time", 0.0)) / 60.0)
	var summary := "Latest save (slot %d): %s, %d min played" % [latest + 1, place.capitalize(), minutes]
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

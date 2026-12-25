extends Control
## Options, opened from the title screen or the pause menu. Up/down picks a
## setting, left/right (or advance) changes it; changes apply at once and are
## saved when you leave. "Controls" lists every rebindable action with its
## keyboard and gamepad binding: pick one and press the new key or button
## (Esc cancels).

signal closed

const STEPS := 10

var _menu: MenuList
## Holds the menu; scrolls to keep the selected row in view if a page is long.
var _scroll: ScrollContainer
var _title: Label
var _help: Label
var _page := &"main"
## Action being rebound (waiting for input), or &"".
var _capturing := &""
var _capture_frame := -1
var _items: Array[StringName] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	visible = false


func open() -> void:
	visible = true
	_show_page(&"main")


func close() -> void:
	Settings.save_settings()
	visible = false
	closed.emit()


func is_capturing() -> bool:
	return _capturing != &""


func _show_page(page: StringName) -> void:
	_page = page
	_menu.selected = 0
	_refresh()


func _refresh() -> void:
	var labels := PackedStringArray()
	_items.clear()
	if _page == &"main":
		_title.text = "OPTIONS"
		for row in [
				[&"master", "Master volume     %d%%" % roundi(Settings.master_volume * 100)],
				[&"music", "Music volume      %d%%" % roundi(Settings.music_volume * 100)],
				[&"sfx", "Effects volume    %d%%" % roundi(Settings.sfx_volume * 100)],
				[&"shake", "Screen shake      %s" % Settings.SHAKE_NAMES[_shake_index()]],
				[&"rumble", "Rumble            %s" % Settings.RUMBLE_NAMES[_rumble_index()]],
				[&"hitstop", "Hitstop           %s" % ("On" if Settings.hitstop else "Off")],
				[&"flashing", "Reduce flashing   %s" % ("On" if Settings.reduce_flashing else "Off")],
				[&"text", "Text speed        %s" % Settings.TEXT_SPEED_NAMES[Settings.text_speed_index]],
				[&"assist_health", "Assist: health    %s" % ("+3" if Settings.assist_health else "Off")],
				[&"assist_windups", "Assist: wind-ups  %s" % ("Slower" if Settings.assist_windups else "Off")],
				[&"contrast", "Warnings          %s" % ("High contrast" if Settings.high_contrast else "Normal")],
				[&"marks", "Tracks, prints    %s" % ("On" if Settings.ground_marks else "Off")],
				[&"fullscreen", "Fullscreen        %s" % ("On" if Settings.fullscreen else "Off")],
				[&"controls", "Controls..."], [&"defaults", "Reset everything"], [&"back", "Back"]]:
			_items.append(row[0])
			labels.append(row[1])
		_help.text = "Left / right to change. Settings are saved when you leave."
	else:
		_title.text = "CONTROLS"
		for entry in Settings.REBINDABLE:
			_items.append(entry[0])
			var waiting: bool = _capturing == entry[0]
			labels.append("%-16s %-14s %s" % [entry[1], "...press a key" if waiting else Settings.label(entry[0], false), Settings.label(entry[0], true)])
		_items.append(&"reset_controls")
		labels.append("Reset controls")
		_items.append(&"back")
		labels.append("Back")
		_help.text = "Pick an action, then press a key, mouse button or gamepad button for it. Esc cancels."
	var keep := _menu.selected
	_menu.set_items(labels)
	_menu.select(keep)


func _process(_delta: float) -> void:
	if not visible or is_capturing():
		return
	if Input.is_action_just_pressed("ui_cancel") or Input.is_action_just_pressed("pause"):
		if _page == &"controls":
			_show_page(&"main")
		else:
			close()
		return
	if _page != &"main" or _items.is_empty():
		return
	var step := 0
	if Input.is_action_just_pressed("ui_left") or Input.is_action_just_pressed("move_left"):
		step = -1
	elif Input.is_action_just_pressed("ui_right") or Input.is_action_just_pressed("move_right"):
		step = 1
	if step != 0:
		_adjust(_items[_menu.selected], step)


func _input(event: InputEvent) -> void:
	if not visible or not is_capturing() or Engine.get_process_frames() == _capture_frame:
		return
	if not event.is_pressed() or event.is_echo():
		return
	if event is InputEventKey and event.physical_keycode == KEY_ESCAPE:
		_capturing = &""
		_refresh()
		get_viewport().set_input_as_handled()
		return
	var usable := event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton \
			or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.6)
	if usable:
		Settings.rebind(_capturing, event)
		AudioManager.play_sfx(&"ui_select", -4.0, 1.0, 0.0)
		_capturing = &""
		_menu.lock()
		_refresh()
		get_viewport().set_input_as_handled()


func _on_chosen(index: int) -> void:
	var item := _items[index]
	match item:
		&"controls":
			_show_page(&"controls")
		&"defaults":
			Settings.reset_all()
			_refresh()
		&"reset_controls":
			Settings.reset_controls()
			_refresh()
		&"back":
			if _page == &"controls":
				_show_page(&"main")
			else:
				close()
		_:
			if _page == &"controls":
				_capturing = item
				_capture_frame = Engine.get_process_frames()
				_refresh()
			else:
				_adjust(item, 1)


func _adjust(item: StringName, step: int) -> void:
	match item:
		&"master":
			Settings.master_volume = _step_volume(Settings.master_volume, step)
		&"music":
			Settings.music_volume = _step_volume(Settings.music_volume, step)
		&"sfx":
			Settings.sfx_volume = _step_volume(Settings.sfx_volume, step)
		&"shake":
			Settings.screen_shake = Settings.SHAKE_LEVELS[wrapi(_shake_index() + step, 0, Settings.SHAKE_LEVELS.size())]
		&"rumble":
			Settings.rumble = Settings.RUMBLE_LEVELS[wrapi(_rumble_index() + step, 0, Settings.RUMBLE_LEVELS.size())]
			GameFeel.rumble(0.6, 0.2)  # a taste of the new strength
		&"hitstop":
			Settings.hitstop = not Settings.hitstop
		&"flashing":
			Settings.reduce_flashing = not Settings.reduce_flashing
		&"text":
			Settings.text_speed_index = wrapi(Settings.text_speed_index + step, 0, Settings.TEXT_SPEEDS.size())
		&"fullscreen":
			Settings.fullscreen = not Settings.fullscreen
		&"assist_health":
			Settings.assist_health = not Settings.assist_health
		&"assist_windups":
			Settings.assist_windups = not Settings.assist_windups
		&"contrast":
			Settings.high_contrast = not Settings.high_contrast
		&"marks":
			Settings.ground_marks = not Settings.ground_marks
		_:
			return
	Settings.apply()
	AudioManager.play_sfx(&"ui_move", -4.0, 1.0, 0.0)
	_refresh()


func _step_volume(value: float, step: int) -> float:
	return clampf(roundf(value * STEPS + step) / STEPS, 0.0, 1.0)


func _rumble_index() -> int:
	var best := 0
	for i in Settings.RUMBLE_LEVELS.size():
		if absf(Settings.RUMBLE_LEVELS[i] - Settings.rumble) < absf(Settings.RUMBLE_LEVELS[best] - Settings.rumble):
			best = i
	return best


func _shake_index() -> int:
	var best := 0
	for i in Settings.SHAKE_LEVELS.size():
		if absf(Settings.SHAKE_LEVELS[i] - Settings.screen_shake) < absf(Settings.SHAKE_LEVELS[best] - Settings.screen_shake):
			best = i
	return best


func _follow_selection(index: int) -> void:
	var button := _menu.button_at(index)
	if button:
		_scroll.ensure_control_visible.call_deferred(button)


func _build() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.02, 0.05, 0.9)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_title = DialogStyle.label(16, DialogStyle.HIGHLIGHT)
	_title.position = Vector2(40, 22)
	add_child(_title)
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(36, 48)
	_scroll.size = Vector2(470, 284)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	add_child(_scroll)
	_menu = MenuList.new()
	_menu.font_size = 10
	_menu.row_padding = 1
	_menu.custom_minimum_size = Vector2(460, 0)
	_menu.chosen.connect(_on_chosen)
	_menu.selection_changed.connect(_follow_selection)
	_scroll.add_child(_menu)
	_help = DialogStyle.label(9, DialogStyle.DIM_TEXT)
	_help.position = Vector2(40, 336)
	add_child(_help)

extends Control
## The modal conversation box: portrait, name plate, typewriter text with voice
## blips, and a choice list you can drive with keys, a gamepad or the mouse.
##
## Advance (E / Space / Enter / click / A) finishes the line being typed, or
## shows the next one. Choices: up/down (W/S, arrows, stick, D-pad) and advance,
## or hover and click.

const CHARS_PER_SECOND := 45.0
const COMMA_PAUSE := 0.1
const STOP_PAUSE := 0.22
const PANEL_RECT := Rect2(16, 262, 608, 90)
const PORTRAIT_SIZE := 74.0
const CHOICE_WIDTH := 300.0
const CHOICE_HEIGHT := 16.0
## Characters that don't get a blip.
const QUIET := " .,!?;:-'\"()"

var _panel: Panel
var _portrait: Portrait
var _name_panel: PanelContainer
var _name_label: Label
var _text: Label
var _more: ColorRect
var _choices_panel: PanelContainer
var _choices_box: VBoxContainer
var _buttons: Array[Button] = []

var _line: Dictionary = {}
var _typing := false
var _typed := 0.0
var _pause := 0.0
var _blip_count := 0
var _selected := 0
## Input is ignored on the frame new content appears, so the press that opened
## or advanced the dialog isn't counted twice.
var _locked_frame := -1


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_build()
	Dialogue.line_started.connect(_on_line_started)
	Dialogue.choices_started.connect(_on_choices_started)
	Dialogue.conversation_ended.connect(_on_conversation_ended)


func is_typing() -> bool:
	return _typing


func choice_buttons() -> Array[Button]:
	return _buttons


func _process(delta: float) -> void:
	if not visible:
		return
	_type(delta)
	_more.visible = not _typing and not _choices_panel.visible and fmod(Time.get_ticks_msec() / 1000.0, 0.8) < 0.5
	if Engine.get_process_frames() == _locked_frame:
		return
	if _choices_panel.visible:
		if Input.is_action_just_pressed("move_up") or Input.is_action_just_pressed("ui_up"):
			_select(_selected - 1)
		elif Input.is_action_just_pressed("move_down") or Input.is_action_just_pressed("ui_down"):
			_select(_selected + 1)
		elif Input.is_action_just_pressed("advance_dialog") and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_confirm(_selected)
	elif Input.is_action_just_pressed("advance_dialog"):
		if _typing:
			_finish_typing()
		else:
			_lock()
			Dialogue.advance()


func _on_line_started(line: Dictionary) -> void:
	_lock()
	visible = true
	_clear_choices()
	_line = line
	var data: CharacterData = line.character
	var narration := data == null and String(line.speaker).is_empty()
	_portrait.visible = not narration
	_text.position.x = 10.0 if narration else PORTRAIT_SIZE + 18.0
	_text.size.x = PANEL_RECT.size.x - _text.position.x - 12.0
	_text.add_theme_color_override(&"font_color", Color(0.85, 0.82, 0.74) if narration else DialogStyle.TEXT)
	_portrait.character = data
	_name_label.text = line.name
	_name_label.add_theme_color_override(&"font_color", data.color.lightened(0.35) if data else DialogStyle.HIGHLIGHT)
	_name_panel.visible = not String(line.name).is_empty()
	_text.text = line.text
	_text.visible_characters = 0
	_typed = 0.0
	_pause = 0.0
	_blip_count = 0
	_typing = true
	_portrait.talking = true
	if Settings.text_speed() > 50.0:
		_finish_typing()


func _on_choices_started(options: PackedStringArray) -> void:
	_lock()
	visible = true
	_finish_typing()
	_clear_choices()
	for i in options.size():
		var button := Button.new()
		button.text = options[i]
		button.focus_mode = Control.FOCUS_NONE
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(CHOICE_WIDTH - 10, CHOICE_HEIGHT)
		button.add_theme_font_size_override(&"font_size", 10)
		button.mouse_entered.connect(_select.bind(i))
		button.pressed.connect(_confirm.bind(i))
		_choices_box.add_child(button)
		_buttons.append(button)
	var height := options.size() * (CHOICE_HEIGHT + 2) + 8
	_choices_panel.position = Vector2(PANEL_RECT.end.x - CHOICE_WIDTH, PANEL_RECT.position.y - height - 6)
	_choices_panel.size = Vector2(CHOICE_WIDTH, height)
	_choices_panel.visible = true
	_select(0)


func _on_conversation_ended() -> void:
	visible = false
	_typing = false
	_portrait.talking = false
	_clear_choices()


func _type(delta: float) -> void:
	if not _typing:
		return
	if _pause > 0.0:
		_pause -= delta
		return
	var total := _text.text.length()
	_typed += CHARS_PER_SECOND * Settings.text_speed() * delta
	while _text.visible_characters < mini(int(_typed), total):
		_text.visible_characters += 1
		var c := _text.text[_text.visible_characters - 1]
		if not QUIET.contains(c):
			_blip_count += 1
			if _blip_count % 2 == 1:
				_blip()
		if c in ".!?":
			_pause = STOP_PAUSE
		elif c == ",":
			_pause = COMMA_PAUSE
		if _pause > 0.0:
			_typed = _text.visible_characters
			break
	if _text.visible_characters >= total:
		_finish_typing()


func _finish_typing() -> void:
	_typing = false
	_text.visible_characters = -1
	_portrait.talking = false


func _blip() -> void:
	var data: CharacterData = _line.get("character")
	if data and data.silent:
		return
	var pitch := data.blip_pitch if data else 1.0
	var variance := data.blip_variance if data else 0.06
	AudioManager.play_blip(pitch * randf_range(1.0 - variance, 1.0 + variance))


func _select(index: int) -> void:
	if _buttons.is_empty():
		return
	var moved := wrapi(index, 0, _buttons.size()) != _selected
	_selected = wrapi(index, 0, _buttons.size())
	if moved:
		AudioManager.play_sfx(&"ui_move", -6.0, 1.0, 0.0)
	for i in _buttons.size():
		var chosen := i == _selected
		_buttons[i].add_theme_color_override(&"font_color", DialogStyle.HIGHLIGHT if chosen else DialogStyle.DIM_TEXT)
		_buttons[i].add_theme_color_override(&"font_hover_color", DialogStyle.HIGHLIGHT if chosen else DialogStyle.DIM_TEXT)
		_buttons[i].text = ("> " if chosen else "  ") + _buttons[i].text.trim_prefix("> ").trim_prefix("  ")


func _confirm(index: int) -> void:
	if not _choices_panel.visible or Engine.get_process_frames() == _locked_frame:
		return
	_clear_choices()
	_lock()
	AudioManager.play_sfx(&"ui_select", -4.0, 1.0, 0.0)
	Dialogue.choose(index)


func _clear_choices() -> void:
	for button in _buttons:
		button.queue_free()
	_buttons.clear()
	_choices_panel.visible = false


func _lock() -> void:
	_locked_frame = Engine.get_process_frames()


func _build() -> void:
	_panel = Panel.new()
	_panel.position = PANEL_RECT.position
	_panel.size = PANEL_RECT.size
	_panel.add_theme_stylebox_override(&"panel", DialogStyle.panel())
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)

	_portrait = Portrait.new()
	_portrait.position = Vector2(8, 8)
	_portrait.size = Vector2(PORTRAIT_SIZE, PORTRAIT_SIZE)
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_portrait)

	_text = DialogStyle.label(11)
	_text.position = Vector2(PORTRAIT_SIZE + 18, 9)
	_text.size = Vector2(PANEL_RECT.size.x - PORTRAIT_SIZE - 30, PANEL_RECT.size.y - 18)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_panel.add_child(_text)

	_more = ColorRect.new()
	_more.color = DialogStyle.HIGHLIGHT
	_more.size = Vector2(5, 3)
	_more.position = Vector2(PANEL_RECT.size.x - 12, PANEL_RECT.size.y - 9)
	_more.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_more)

	_name_panel = PanelContainer.new()
	_name_panel.add_theme_stylebox_override(&"panel", DialogStyle.panel())
	_name_panel.position = Vector2(PANEL_RECT.position.x + PORTRAIT_SIZE + 12, PANEL_RECT.position.y - 15)
	_name_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label = DialogStyle.label(10, DialogStyle.HIGHLIGHT)
	_name_panel.add_child(_name_label)
	add_child(_name_panel)

	_choices_panel = PanelContainer.new()
	_choices_panel.add_theme_stylebox_override(&"panel", DialogStyle.panel())
	_choices_panel.visible = false
	_choices_box = VBoxContainer.new()
	_choices_box.add_theme_constant_override(&"separation", 2)
	_choices_panel.add_child(_choices_box)
	add_child(_choices_panel)

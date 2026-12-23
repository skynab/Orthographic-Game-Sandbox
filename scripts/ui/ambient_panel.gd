extends Control
## Corner panel for ambient conversations (Dialogue.play_ambient): radio calls
## now, crew chatter on the road later. Types lines out like the dialog box but
## never takes input or pauses anything.

const CHARS_PER_SECOND := 40.0
const PANEL_RECT := Rect2(398, 30, 234, 50)
const PORTRAIT_SIZE := 34.0

var _panel: Panel
var _portrait: Portrait
var _name_label: Label
var _text: Label
var _line: Dictionary = {}
var _typed := 0.0
var _blip_count := 0
var _hide_timer := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	_panel.visible = false
	Dialogue.ambient_line_started.connect(_on_line)
	Dialogue.ambient_ended.connect(func() -> void: _hide_timer = 0.6)


func current_text() -> String:
	return _text.text if _panel.visible else ""


func _on_line(line: Dictionary) -> void:
	_line = line
	_hide_timer = 0.0
	_panel.visible = true
	var data: CharacterData = line.character
	if data and data.portrait_style == CharacterData.PortraitStyle.RADIO:
		AudioManager.play_sfx(&"radio", -4.0)
	_portrait.character = data
	_portrait.talking = true
	_name_label.text = line.name
	_name_label.add_theme_color_override(&"font_color", data.color.lightened(0.35) if data else DialogStyle.HIGHLIGHT)
	_text.text = line.text
	_text.visible_characters = 0
	_typed = 0.0
	_blip_count = 0


func _process(delta: float) -> void:
	if _hide_timer > 0.0:
		_hide_timer -= delta
		if _hide_timer <= 0.0:
			_panel.visible = false
	if not _panel.visible or _text.visible_characters < 0:
		return
	_typed += CHARS_PER_SECOND * minf(Settings.text_speed(), 4.0) * delta
	var total := _text.text.length()
	while _text.visible_characters < mini(int(_typed), total):
		_text.visible_characters += 1
		if _text.text[_text.visible_characters - 1] != " ":
			_blip_count += 1
			var data: CharacterData = _line.get("character")
			if _blip_count % 3 == 1 and not (data and data.silent):
				AudioManager.play_blip(data.blip_pitch if data else 1.0, -16.0)
	if _text.visible_characters >= total:
		_text.visible_characters = -1
		_portrait.talking = false


func _build() -> void:
	_panel = Panel.new()
	_panel.position = PANEL_RECT.position
	_panel.size = PANEL_RECT.size
	_panel.add_theme_stylebox_override(&"panel", DialogStyle.panel(Color(0.08, 0.07, 0.11, 0.85)))
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	_portrait = Portrait.new()
	_portrait.position = Vector2(6, 8)
	_portrait.size = Vector2(PORTRAIT_SIZE, PORTRAIT_SIZE)
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_portrait)
	_name_label = DialogStyle.label(9, DialogStyle.HIGHLIGHT)
	_name_label.position = Vector2(PORTRAIT_SIZE + 12, 3)
	_panel.add_child(_name_label)
	_text = DialogStyle.label(9)
	_text.position = Vector2(PORTRAIT_SIZE + 12, 15)
	_text.size = Vector2(PANEL_RECT.size.x - PORTRAIT_SIZE - 18, PANEL_RECT.size.y - 18)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel.add_child(_text)

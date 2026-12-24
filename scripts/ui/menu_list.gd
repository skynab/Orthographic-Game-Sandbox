class_name MenuList
extends VBoxContainer
## A vertical menu driven by keys, gamepad or mouse: up/down (W/S, arrows,
## stick, D-pad) moves, advance (E / Space / Enter / A) or a click picks.
## Works while the game is paused. Only reacts while visible and `active`.

signal chosen(index: int)
signal selection_changed(index: int)

@export var font_size := 11
## Space above and below each row's text, in pixels (-1: the theme's own).
## Long menus (Options) use a small value so every row fits on screen.
@export var row_padding := -1

var active := true
var selected := 0

var _buttons: Array[Button] = []
var _labels: PackedStringArray = []
var _locked_frame := -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_theme_constant_override(&"separation", 2)


func set_items(labels: PackedStringArray) -> void:
	for button in _buttons:
		button.queue_free()
	_buttons.clear()
	_labels = labels
	for i in labels.size():
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.flat = true
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_font_size_override(&"font_size", font_size)
		if row_padding >= 0:
			var plain := StyleBoxEmpty.new()
			plain.content_margin_top = row_padding
			plain.content_margin_bottom = row_padding
			plain.content_margin_left = 4
			plain.content_margin_right = 4
			for style in [&"normal", &"hover", &"pressed", &"focus", &"hover_pressed"]:
				button.add_theme_stylebox_override(style, plain)
		button.mouse_entered.connect(select.bind(i))
		button.pressed.connect(_pick.bind(i))
		add_child(button)
		_buttons.append(button)
	select(clampi(selected, 0, maxi(labels.size() - 1, 0)))
	lock()


func select(index: int) -> void:
	if _buttons.is_empty():
		return
	var moved := wrapi(index, 0, _buttons.size()) != selected
	selected = wrapi(index, 0, _buttons.size())
	if moved and is_visible_in_tree():
		AudioManager.play_sfx(&"ui_move", -6.0, 1.0, 0.0)
	for i in _buttons.size():
		var on := i == selected
		_buttons[i].text = ("> " if on else "  ") + _labels[i]
		_buttons[i].add_theme_color_override(&"font_color", DialogStyle.HIGHLIGHT if on else DialogStyle.DIM_TEXT)
		_buttons[i].add_theme_color_override(&"font_hover_color", DialogStyle.HIGHLIGHT if on else DialogStyle.DIM_TEXT)
	selection_changed.emit(selected)


## The row's button (for scrolling it into view), or null.
func button_at(index: int) -> Button:
	return _buttons[index] if index >= 0 and index < _buttons.size() else null


## Ignore input for the rest of this frame (the press that opened the menu).
func lock() -> void:
	_locked_frame = Engine.get_process_frames()


func _process(_delta: float) -> void:
	if not active or not is_visible_in_tree() or Engine.get_process_frames() == _locked_frame:
		return
	if Input.is_action_just_pressed("move_up") or Input.is_action_just_pressed("ui_up"):
		select(selected - 1)
	elif Input.is_action_just_pressed("move_down") or Input.is_action_just_pressed("ui_down"):
		select(selected + 1)
	elif Input.is_action_just_pressed("advance_dialog") and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_pick(selected)


func _pick(index: int) -> void:
	if not active or Engine.get_process_frames() == _locked_frame:
		return
	lock()
	AudioManager.play_sfx(&"ui_select", -4.0, 1.0, 0.0)
	chosen.emit(index)

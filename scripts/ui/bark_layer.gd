extends Control
## Floating text above things in the world: barks (EventBus.bark_requested) and
## the interaction prompt for whatever the player is in reach of.

const BARK_FONT_SIZE := 9
const PROMPT_FONT_SIZE := 9
const BARK_HEIGHT := 2.3

var _font: Font
## Each: {target: Node3D, text: String, time_left: float}
var _barks: Array[Dictionary] = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	EventBus.bark_requested.connect(_on_bark_requested)
	# A bark left over from just before a conversation would talk over it.
	EventBus.dialog_started.connect(func(_id: StringName) -> void: _barks.clear())


## Text currently shown above `target` ("" if none).
func bark_text_for(target: Node3D) -> String:
	for bark in _barks:
		if bark.target == target:
			return bark.text
	return ""


func _on_bark_requested(target: Node3D, text: String, duration: float) -> void:
	_barks = _barks.filter(func(bark: Dictionary) -> bool: return bark.target != target)
	_barks.append({"target": target, "text": text, "time_left": duration})


func _process(delta: float) -> void:
	for bark in _barks:
		bark.time_left -= delta
	_barks = _barks.filter(func(bark: Dictionary) -> bool:
		return bark.time_left > 0.0 and is_instance_valid(bark.target))
	queue_redraw()


func _draw() -> void:
	var cam := get_tree().get_first_node_in_group("pixel_camera") as PixelCamera
	if cam == null:
		return
	var view := cam.get_viewport().get_parent() as PixelView
	var offset := view.global_position if view else Vector2.ZERO
	var interactor := get_tree().get_first_node_in_group("interactor")
	var focused: Interactable = null
	if interactor and not Dialogue.is_active and not SceneLoader.is_traveling:
		focused = interactor.get(&"focused_interactable") as Interactable

	for bark in _barks:
		var target: Node3D = bark.target
		if not target.is_inside_tree():
			continue  # its level is being swapped out
		# The interaction prompt wins over a bark from the same character.
		if focused and focused.owner == target:
			continue
		var anchor := cam.unproject_position(target.global_position + Vector3.UP * BARK_HEIGHT) + offset
		_draw_bubble(anchor, bark.text, BARK_FONT_SIZE, DialogStyle.TEXT)

	if focused:
		var key := Settings.label(&"interact", InputMode.using_gamepad)
		var anchor := cam.unproject_position(focused.prompt_position()) + offset
		_draw_bubble(anchor, "[%s] %s" % [key, focused.prompt], PROMPT_FONT_SIZE, DialogStyle.HIGHLIGHT)


func _draw_bubble(anchor: Vector2, text: String, font_size: int, color: Color) -> void:
	var text_size := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var box := Rect2((anchor - Vector2(text_size.x / 2.0 + 4, text_size.y + 4)).round(), (text_size + Vector2(8, 4)).round())
	draw_rect(box, DialogStyle.BG)
	draw_rect(box, DialogStyle.BORDER, false, 1.0)
	# Little tail pointing down at the speaker.
	draw_rect(Rect2(box.get_center().x - 1, box.end.y, 3, 2), DialogStyle.BORDER)
	var baseline := Vector2(box.position.x + 4, box.position.y + 2 + _font.get_ascent(font_size))
	draw_string(_font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

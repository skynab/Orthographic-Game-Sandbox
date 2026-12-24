extends Control
## The ending: a black screen of epilogue cards ("epilogue_<ending>" in
## final.dlg, one card per line, so the cards depend on your flags), then the
## ending's name. Press to move on (or wait). The game is paused throughout.

signal finished

const DIALOGUE := "res://data/dialogue/final.dlg"
const FADE := 0.8
## A card stays this long before moving on by itself.
const CARD_TIME := 7.0

var cards: PackedStringArray = []
var ending := &""
## Index of the card on screen; cards.size() is the title card.
var index := -1

var _shade: ColorRect
var _text: Label
var _title: Label
var _footer: Label
var _alpha := 0.0
var _shown_for := 0.0
var _leaving := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	visible = false


## The epilogue lines for an ending, worked out from the current flags.
static func cards_for(id: StringName) -> PackedStringArray:
	var lines := PackedStringArray()
	var runner := DialogueRunner.new(Dialogue.get_dialogue(DIALOGUE), DialogueContext.new())
	runner.loader = Dialogue.get_dialogue
	if not runner.start("epilogue_" + String(id)):
		return lines
	var event := runner.next()
	while event.type != "end":
		if event.type == "line":
			lines.append(event.text)
		elif event.type == "choices":
			runner.choose(0)
		event = runner.next()
	return lines


func play(id: StringName) -> void:
	ending = id
	cards = cards_for(id)
	index = -1
	_leaving = false
	visible = true
	get_tree().paused = true
	AudioManager.play_music(&"ending", 2.0)
	_next()


func _next() -> void:
	index += 1
	_shown_for = 0.0
	_alpha = 0.0
	if index < cards.size():
		_text.text = cards[index]
		_title.text = ""
		_footer.text = ""
	elif index == cards.size():
		_text.text = ""
		_title.text = String(GameState.ENDINGS.get(ending, "THE END"))
		_footer.text = "Thanks for playing ASHWAY"
	else:
		_leaving = true


func _process(delta: float) -> void:
	if not visible:
		return
	_shade.color.a = minf(_shade.color.a + delta / FADE, 1.0)
	if _leaving:
		_alpha = maxf(_alpha - delta / FADE, 0.0)
		if _alpha <= 0.0:
			visible = false
			_shade.color.a = 0.0
			get_tree().paused = false
			finished.emit()
	else:
		_alpha = minf(_alpha + delta / FADE, 1.0)
		_shown_for += delta
		if _shown_for >= CARD_TIME and index < cards.size():
			_next()
	for label in [_text, _title, _footer]:
		label.modulate.a = _alpha


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _leaving or not event.is_pressed() or event.is_echo():
		return
	if event.is_action("ui_accept") or event.is_action("interact") or event.is_action("attack") or event.is_action("pause"):
		get_viewport().set_input_as_handled()
		# The first press while a card fades in just finishes the fade.
		if _alpha < 1.0:
			_alpha = 1.0
		else:
			_next()


func _build() -> void:
	_shade = ColorRect.new()
	_shade.color = Color(0.02, 0.02, 0.03, 0.0)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)
	_text = DialogStyle.label(10)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	_text.offset_left = 120
	_text.offset_right = -120
	add_child(_text)
	_title = DialogStyle.label(16, DialogStyle.HIGHLIGHT)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Anchored to the vertical middle: offsets are from the screen's centre line.
	_title.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
	_title.offset_top = -22
	_title.offset_bottom = 0
	add_child(_title)
	_footer = DialogStyle.label(9, DialogStyle.DIM_TEXT)
	_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
	_footer.offset_top = 8
	_footer.offset_bottom = 24
	add_child(_footer)

class_name Portrait
extends Control
## A character's portrait: their texture if they have one, otherwise the pixel
## portrait PortraitPainter paints from their CharacterData. The mouth moves
## while `talking` is true, and faces blink now and then. Size it to a whole
## multiple of PortraitPainter.SIZE (37) so the pixels stay square.

const FLAP_SECONDS := 0.09
const BLINK_SECONDS := 0.12

var character: CharacterData:
	set(value):
		character = value
		_blink_timer = randf_range(1.5, 3.5)
		queue_redraw()
var talking := false

var _mouth_open := false
var _flap_timer := 0.0
var _blinking := false
var _blink_timer := 2.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## The frame showing now (a PortraitPainter.Frame).
func frame() -> int:
	return (PortraitPainter.Frame.TALK if _mouth_open else PortraitPainter.Frame.IDLE) + (2 if _blinking else 0)


func _process(delta: float) -> void:
	if talking:
		_flap_timer -= delta
		if _flap_timer <= 0.0:
			_flap_timer = FLAP_SECONDS
			_mouth_open = not _mouth_open
			queue_redraw()
	elif _mouth_open:
		_mouth_open = false
		queue_redraw()
	if not is_visible_in_tree():
		return
	_blink_timer -= delta
	if _blink_timer <= 0.0:
		_blinking = not _blinking
		_blink_timer = BLINK_SECONDS if _blinking else randf_range(2.5, 5.0)
		queue_redraw()


func _draw() -> void:
	var box := Rect2(Vector2.ZERO, size)
	if character and character.portrait:
		draw_rect(box, character.accent)
		draw_texture_rect(character.portrait, box, false)
	else:
		draw_texture_rect(PortraitPainter.texture(character, frame()), box, false)
	draw_rect(box, Color(0.75, 0.7, 0.62), false, 1.0)

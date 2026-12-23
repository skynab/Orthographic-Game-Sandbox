class_name DialogStyle
## Shared look for the dialogue UI (panels and text), sized for the 640x360 canvas.

const BG := Color(0.08, 0.07, 0.11, 0.94)
const BORDER := Color(0.62, 0.56, 0.5)
const TEXT := Color(0.95, 0.92, 0.85)
const DIM_TEXT := Color(0.75, 0.72, 0.66)
const HIGHLIGHT := Color(0.98, 0.84, 0.42)


static func panel(bg: Color = BG, border: Color = BORDER) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(1)
	box.set_content_margin_all(4)
	return box


static func label(font_size: int, color: Color = TEXT) -> Label:
	var text := Label.new()
	text.add_theme_font_size_override(&"font_size", font_size)
	text.add_theme_color_override(&"font_color", color)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return text

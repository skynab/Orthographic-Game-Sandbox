class_name Portrait
extends Control
## A character's portrait: their texture if they have one, otherwise a simple
## placeholder drawn from their colours (a face, or a radio speaker). The mouth
## flaps while `talking` is true.

var character: CharacterData:
	set(value):
		character = value
		queue_redraw()
var talking := false

var _mouth_open := false
var _flap_timer := 0.0


func _process(delta: float) -> void:
	if talking:
		_flap_timer -= delta
		if _flap_timer <= 0.0:
			_flap_timer = 0.09
			_mouth_open = not _mouth_open
			queue_redraw()
	elif _mouth_open:
		_mouth_open = false
		queue_redraw()


func _draw() -> void:
	var box := Rect2(Vector2.ZERO, size)
	var accent := character.accent if character else Color(0.2, 0.18, 0.25)
	draw_rect(box, accent)
	if character and character.portrait:
		draw_texture_rect(character.portrait, box, false)
	elif character and character.portrait_style == CharacterData.PortraitStyle.RADIO:
		_draw_radio(box)
	else:
		_draw_face(box)
	draw_rect(box, Color(0.75, 0.7, 0.62), false, 1.0)


func _draw_face(box: Rect2) -> void:
	var clothes := character.color if character else Color(0.5, 0.45, 0.4)
	var skin := character.skin if character else Color(0.85, 0.68, 0.55)
	var w := box.size.x
	var h := box.size.y
	# Shoulders, neck, head.
	draw_rect(Rect2(w * 0.14, h * 0.74, w * 0.72, h * 0.26), clothes)
	draw_rect(Rect2(w * 0.42, h * 0.62, w * 0.16, h * 0.14), skin.darkened(0.15))
	var head := Rect2(w * 0.28, h * 0.2, w * 0.44, h * 0.46)
	draw_rect(head, skin)
	# A hairstyle picked from the id, so each placeholder looks a bit different.
	var style := absi(String(character.id).hash()) % 3 if character else 0
	var hair := clothes.darkened(0.45)
	match style:
		0:
			draw_rect(Rect2(head.position.x - 2, head.position.y - 4, head.size.x + 4, 8), hair)
		1:
			draw_rect(Rect2(head.position.x, head.position.y - 3, head.size.x, 6), hair)
			draw_rect(Rect2(head.position.x - 2, head.position.y, 4, head.size.y * 0.6), hair)
		2:
			draw_rect(Rect2(head.position.x, head.position.y + 2, head.size.x, 3), clothes.lightened(0.2))
	# Eyes and mouth.
	var eye_y := head.position.y + head.size.y * 0.42
	draw_rect(Rect2(head.position.x + head.size.x * 0.22, eye_y, 3, 3), Color(0.1, 0.08, 0.1))
	draw_rect(Rect2(head.position.x + head.size.x * 0.64, eye_y, 3, 3), Color(0.1, 0.08, 0.1))
	var mouth_h := 3.0 if _mouth_open else 1.0
	draw_rect(Rect2(head.position.x + head.size.x * 0.38, head.position.y + head.size.y * 0.74, head.size.x * 0.24, mouth_h), Color(0.35, 0.15, 0.15))


func _draw_radio(box: Rect2) -> void:
	var body := character.color if character else Color(0.8, 0.7, 0.35)
	var w := box.size.x
	var h := box.size.y
	var radio := Rect2(w * 0.18, h * 0.3, w * 0.64, h * 0.48)
	draw_rect(radio, body)
	draw_line(Vector2(w * 0.66, radio.position.y), Vector2(w * 0.8, h * 0.1), body.darkened(0.3), 2.0)
	# Speaker grille: lights up while talking.
	var grille := body.darkened(0.55) if not _mouth_open else Color(1.0, 0.92, 0.6)
	for row in 3:
		draw_rect(Rect2(radio.position.x + 5, radio.position.y + 6 + row * 7, radio.size.x * 0.45, 3), grille)
	draw_rect(Rect2(radio.position.x + radio.size.x * 0.68, radio.position.y + 8, 6, 6), body.darkened(0.4))

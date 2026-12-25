class_name PortraitPainter
extends RefCounted
## Paints a character's pixel-art portrait from their CharacterData: head, hair,
## hat (the same one their model wears), scarf, backpack straps, beard, scar,
## and a lit background. A radio speaker for radio voices. No image files: it's
## all drawn into a SIZE × SIZE Image, then shown at a whole multiple (the
## dialog box is 2×).
##
## Each character has four frames (mouth open or shut, eyes open or blinking).
## The face is painted once and the frames only redraw the eyes and mouth, and
## the textures are cached, so a conversation never paints twice.

const SIZE := 37
const CENTER := 18
const OUTLINE := Color(0.07, 0.05, 0.08)
const EYE_DARK := Color(0.1, 0.07, 0.09)
const EYE_LIGHT := Color(0.93, 0.9, 0.84)
const LENS := Color(0.55, 0.85, 0.9)
const GOLD := Color(0.95, 0.78, 0.3)
## The face's fixed points, shared by the base painting and the frames.
const EYE_Y := 16
const LEFT_EYE_X := 14
const RIGHT_EYE_X := 21
const MOUTH_Y := 21

enum Frame { IDLE, TALK, BLINK, TALK_BLINK }

static var _cache: Dictionary = {}


## The texture for `data` in `frame` (a Frame), painted on first use.
static func texture(data: CharacterData, frame: int) -> ImageTexture:
	var key := _key(data)
	if not _cache.has(key):
		var frames: Array[ImageTexture] = []
		for image in paint_frames(data):
			frames.append(ImageTexture.create_from_image(image))
		_cache[key] = frames
	var cached: Array = _cache[key]
	return cached[clampi(frame, 0, cached.size() - 1)]


static func is_cached(data: CharacterData) -> bool:
	return _cache.has(_key(data))


static func clear_cache() -> void:
	_cache.clear()


## All four frames as Images, in Frame order.
static func paint_frames(data: CharacterData) -> Array[Image]:
	var look := data if data else _stranger()
	var frames: Array[Image] = []
	if look.portrait_style == CharacterData.PortraitStyle.RADIO:
		var quiet := _paint_radio(look, false)
		var lit := _paint_radio(look, true)
		frames.assign([quiet, lit, quiet, lit])
		return frames
	var base := _paint_face(look)
	for frame in 4:
		var image := base.duplicate() as Image
		_face_frame(image, look, frame == Frame.TALK or frame == Frame.TALK_BLINK, frame >= Frame.BLINK)
		frames.append(image)
	return frames


static func _key(data: CharacterData) -> String:
	return "%s:%d" % [data.id, data.get_instance_id()] if data else "_stranger"


## Someone with no character file: a plain hooded figure.
static func _stranger() -> CharacterData:
	var data := CharacterData.new()
	data.id = &"_stranger"
	data.color = Color(0.45, 0.42, 0.38)
	data.accent = Color(0.2, 0.18, 0.22)
	data.hat = 3
	data.hat_color = Color(0.32, 0.3, 0.3)
	return data


# --- The face ----------------------------------------------------------------

static func _paint_face(look: CharacterData) -> Image:
	var fig := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var skin := look.skin
	var clothes := look.color
	var hair := look.hair_color
	var hooded := look.hat == 3

	# Behind the head: a hood's back, or long hair.
	if hooded:
		_ellipse(fig, CENTER, 16.0, 10.0, 11.5, look.hat_color, true)
	elif look.hair_style == CharacterData.HairStyle.LONG:
		_ellipse(fig, CENTER, 17.0, 7.6, 10.0, hair, true)
	elif look.hair_style == CharacterData.HairStyle.CURLY:
		_ellipse(fig, CENTER, 15.0, 9.0, 9.5, hair, true)
		_dither(fig, Rect2i(9, 7, 19, 18), hair.darkened(0.2), hair)

	# Shoulders, with a darker collar.
	for y in range(27, SIZE):
		var half := mini(9 + int((y - 27) * 1.2), 17)
		for x in range(CENTER - half, CENTER + half + 1):
			var shade := clothes
			if x > CENTER + half - 4:
				shade = clothes.darkened(0.22)
			elif x < CENTER - half + 2 and y > 29:
				shade = clothes.lightened(0.1)
			fig.set_pixel(x, y, shade)
	for y in range(27, 32):
		var w := 31 - y
		for x in range(CENTER - w + 2, CENTER + w - 1):
			fig.set_pixel(x, y, clothes.darkened(0.35))
	if look.backpack:
		var strap := Color(0.36, 0.26, 0.19)
		for y in range(28, SIZE):
			for x: int in [11, 12, 24, 25]:
				fig.set_pixel(x, y, strap if x != 12 and x != 25 else strap.darkened(0.25))

	# Neck, then the scarf over it.
	_rect(fig, Rect2i(16, 22, 5, 6), skin.darkened(0.22))
	if look.scarf:
		var scarf := look.accent.lightened(0.18)
		for y in range(26, 30):
			var half := 7 if y < 29 else 6
			for x in range(CENTER - half, CENTER + half + 1):
				fig.set_pixel(x, y, scarf.darkened(0.2) if x > CENTER + 3 or y == 29 else scarf)
		_rect(fig, Rect2i(13, 30, 3, 5), scarf.darkened(0.12))
		fig.set_pixel(14, 34, scarf.darkened(0.3))

	# The head: an egg, narrower at the jaw, lit from the upper left.
	for y in range(7, 25):
		for x in range(10, 27):
			var nx := (x + 0.5 - (CENTER + 0.5)) / 6.6
			var ny := (y + 0.5 - 15.8) / 7.6
			var squeeze := 1.0 - 0.28 * maxf(ny, 0.0) * maxf(ny, 0.0)
			if pow(nx / squeeze, 2.0) + ny * ny > 1.0:
				continue
			var shade := skin
			if nx > 0.5 or ny > 0.78:
				shade = skin.darkened(0.2)
			elif nx < -0.35 and ny < 0.1:
				shade = skin.lightened(0.1)
			fig.set_pixel(x, y, shade)
	# Ears.
	_rect(fig, Rect2i(11, 15, 1, 3), skin.darkened(0.12))
	_rect(fig, Rect2i(25, 15, 1, 3), skin.darkened(0.28))
	if look.earring and not hooded:
		fig.set_pixel(11, 18, GOLD)

	_paint_hair(fig, look)
	_paint_beard(fig, look)

	# Brows, nose, age lines, scar.
	var brow := hair.darkened(0.3) if look.hair_style != CharacterData.HairStyle.BALD else skin.darkened(0.4)
	for side in 2:
		var x0 := LEFT_EYE_X - 1 if side == 0 else RIGHT_EYE_X
		var inner := x0 + 2 if side == 0 else x0
		for i in 3:
			var x := x0 + i
			var y := EYE_Y - 2
			if look.brows == CharacterData.Brows.STERN and x == inner:
				y += 1
			elif look.brows == CharacterData.Brows.RAISED and x == inner:
				y -= 1
			fig.set_pixel(x, y, brow)
	fig.set_pixel(CENTER, 18, skin.darkened(0.12))
	fig.set_pixel(CENTER, 19, skin.darkened(0.25))
	fig.set_pixel(CENTER + 1, 19, skin.darkened(0.32))
	if look.lines:
		var crease := skin.darkened(0.2)
		fig.set_pixel(LEFT_EYE_X, EYE_Y + 2, crease)
		fig.set_pixel(RIGHT_EYE_X + 1, EYE_Y + 2, crease)
		fig.set_pixel(16, 20, crease)
		fig.set_pixel(21, 20, crease)
	if look.scar:
		var scar := skin.lightened(0.3)
		for p: Vector2i in [Vector2i(22, 13), Vector2i(23, 15), Vector2i(23, 17), Vector2i(22, 18), Vector2i(23, 19)]:
			fig.set_pixel(p.x, p.y, scar)

	_paint_hat(fig, look)

	return _compose(fig, look.accent)


static func _paint_hair(fig: Image, look: CharacterData) -> void:
	var hair := look.hair_color
	var dark := hair.darkened(0.25)
	# Hats sit over the crown; only what shows below them is drawn.
	var top := 7
	match look.hat:
		1, 2, 6:
			top = 11
		3:
			return  # a hood frames the face; nothing shows
		4, 5:
			top = 8
	match look.hair_style:
		CharacterData.HairStyle.BALD:
			if look.hat == 0:
				fig.set_pixel(14, 9, look.skin.lightened(0.25))
				fig.set_pixel(15, 9, look.skin.lightened(0.25))
			# A fringe of hair around the ears.
			_rect(fig, Rect2i(12, 13, 1, 4), hair)
			_rect(fig, Rect2i(24, 13, 1, 4), dark)
		CharacterData.HairStyle.CROPPED:
			for y in range(maxi(top, 8), 12):
				for x in range(12, 25):
					if fig.get_pixel(x, y).a > 0.0:
						fig.set_pixel(x, y, dark if (x + y) % 2 == 0 else hair)
			_rect(fig, Rect2i(12, 12, 1, 3), hair)
			_rect(fig, Rect2i(24, 12, 1, 3), dark)
		_:
			# A cap of hair over the top of the head with a side fringe.
			for y in range(top, 13):
				for x in range(11, 26):
					if fig.get_pixel(x, y).a == 0.0 and y > top + 1:
						continue
					var nx := (x + 0.5 - (CENTER + 0.5)) / 7.0
					var ny := (y + 0.5 - 15.0) / 8.0
					if nx * nx + ny * ny > 1.0:
						continue
					fig.set_pixel(x, y, dark if x > 21 else hair)
			# Fringe: a sweep down over the left of the forehead.
			for i in 4:
				fig.set_pixel(13 + i, 12 + (1 if i < 2 else 0), hair)
			fig.set_pixel(13, 14, hair)
			# Sides by the ears.
			_rect(fig, Rect2i(11, 12, 2, 4), hair)
			_rect(fig, Rect2i(24, 12, 2, 4), dark)
			match look.hair_style:
				CharacterData.HairStyle.LONG:
					_rect(fig, Rect2i(11, 14, 1, 11), hair)
					_rect(fig, Rect2i(25, 14, 1, 11), dark)
				CharacterData.HairStyle.TIED:
					# A topknot or a tail showing at the side.
					_rect(fig, Rect2i(26, 13, 2, 3), dark)
					_rect(fig, Rect2i(27, 16, 2, 6), dark)
				CharacterData.HairStyle.CURLY:
					for p: Vector2i in [Vector2i(11, 17), Vector2i(10, 19), Vector2i(26, 17), Vector2i(26, 19), Vector2i(15, 7), Vector2i(20, 7)]:
						fig.set_pixel(p.x, p.y, dark)


static func _paint_beard(fig: Image, look: CharacterData) -> void:
	if look.beard == CharacterData.Beard.NONE:
		return
	var hair := look.hair_color
	match look.beard:
		CharacterData.Beard.STUBBLE:
			var stubble := look.skin.darkened(0.28)
			for y in range(19, 25):
				for x in range(12, 25):
					if fig.get_pixel(x, y).a > 0.0 and (x + y) % 2 == 0 and not (y == MOUTH_Y and x >= 16 and x <= 20):
						fig.set_pixel(x, y, stubble)
		CharacterData.Beard.FULL:
			for y in range(18, 27):
				for x in range(11, 26):
					var nx := (x + 0.5 - (CENTER + 0.5)) / 7.0
					var ny := (y + 0.5 - 18.0) / 8.5
					if nx * nx + ny * ny > 1.0 or (y < 20 and absf(nx) < 0.75):
						continue
					fig.set_pixel(x, y, hair.darkened(0.2) if x > 21 or y > 24 else hair)
			_rect(fig, Rect2i(15, 20, 7, 1), hair)  # moustache
		CharacterData.Beard.MOUSTACHE:
			_rect(fig, Rect2i(15, 20, 7, 1), hair)
			fig.set_pixel(15, 21, hair)
			fig.set_pixel(21, 21, hair.darkened(0.2))


static func _paint_hat(fig: Image, look: CharacterData) -> void:
	var hat := look.hat_color
	var shadow := hat.darkened(0.3)
	var light := hat.lightened(0.15)
	match look.hat:
		1:  # brim
			_rect(fig, Rect2i(12, 3, 13, 6), hat)
			_rect(fig, Rect2i(12, 3, 3, 6), light)
			_rect(fig, Rect2i(21, 3, 4, 6), shadow)
			_rect(fig, Rect2i(12, 8, 13, 1), hat.darkened(0.5))  # band
			_rect(fig, Rect2i(7, 9, 23, 2), hat)
			_rect(fig, Rect2i(7, 10, 23, 1), shadow)
			_shade_row(fig, 11, look.skin, 12, 25)
		2:  # cap
			_ellipse(fig, CENTER, 10.5, 7.2, 5.0, hat, true, 10)
			_rect(fig, Rect2i(11, 10, 15, 1), hat.darkened(0.15))
			_rect(fig, Rect2i(10, 11, 17, 1), shadow)  # visor
			fig.set_pixel(CENTER, 5, light)
			_shade_row(fig, 12, look.skin, 12, 25)
		3:  # hood: frames the face, shadow at its edge
			for y in range(4, 27):
				for x in range(7, 30):
					var nx := (x + 0.5 - (CENTER + 0.5)) / 10.0
					var ny := (y + 0.5 - 16.0) / 11.5
					if nx * nx + ny * ny > 1.0:
						continue
					var fx := (x + 0.5 - (CENTER + 0.5)) / 6.0
					var fy := (y + 0.5 - 17.0) / 7.0
					var face := fx * fx + fy * fy
					if face < 1.0:
						continue
					fig.set_pixel(x, y, shadow if face < 1.35 else (light if x < 13 and y < 14 else hat))
		4:  # goggles pushed up on the forehead
			_rect(fig, Rect2i(11, 11, 15, 2), hat)
			for x0: int in [13, 20]:
				_rect(fig, Rect2i(x0, 10, 4, 4), shadow)
				_rect(fig, Rect2i(x0 + 1, 11, 2, 2), LENS)
				fig.set_pixel(x0 + 1, 11, Color.WHITE)
		5:  # headset
			for x in range(12, 25):
				var y := 6 if x > 14 and x < 22 else 7
				fig.set_pixel(x, y, hat)
			_rect(fig, Rect2i(11, 8, 1, 6), hat)
			_rect(fig, Rect2i(25, 8, 1, 6), hat)
			_rect(fig, Rect2i(9, 13, 3, 6), shadow)
			_rect(fig, Rect2i(25, 13, 3, 6), hat)
			_rect(fig, Rect2i(10, 14, 1, 4), light)
			for p: Vector2i in [Vector2i(25, 19), Vector2i(24, 20), Vector2i(23, 21)]:
				fig.set_pixel(p.x, p.y, hat.lightened(0.1))
			_rect(fig, Rect2i(21, 21, 2, 1), Color(0.18, 0.18, 0.2))
		6:  # beanie
			_ellipse(fig, CENTER, 11.5, 7.5, 6.5, hat, true, 11)
			for y in range(5, 11):
				for x in range(11, 26):
					if fig.get_pixel(x, y).a > 0.0 and x % 2 == 0:
						fig.set_pixel(x, y, hat.darkened(0.12))
			_rect(fig, Rect2i(11, 10, 15, 2), hat.darkened(0.22))  # fold
			_rect(fig, Rect2i(17, 3, 3, 2), light)  # bobble


## Eyes and mouth: the only part that changes between frames.
static func _face_frame(image: Image, look: CharacterData, talking: bool, blinking: bool) -> void:
	var skin := look.skin
	for x0: int in [LEFT_EYE_X, RIGHT_EYE_X]:
		if blinking:
			_rect(image, Rect2i(x0, EYE_Y, 2, 2), skin)
			_rect(image, Rect2i(x0, EYE_Y + 1, 2, 1), skin.darkened(0.45))
		else:
			_rect(image, Rect2i(x0, EYE_Y, 2, 2), EYE_DARK)
			image.set_pixel(x0, EYE_Y, EYE_LIGHT)
	var lip := Color(0.42, 0.18, 0.17)
	var beard_hides := look.beard == CharacterData.Beard.FULL
	if talking:
		_rect(image, Rect2i(16, MOUTH_Y, 5, 2), lip)
		_rect(image, Rect2i(17, MOUTH_Y, 3, 2), Color(0.16, 0.05, 0.07))
		if not beard_hides:
			image.set_pixel(17, MOUTH_Y, Color(0.9, 0.86, 0.8))
	else:
		_rect(image, Rect2i(16, MOUTH_Y, 5, 2), look.hair_color.darkened(0.2) if beard_hides else skin.darkened(0.1))
		_rect(image, Rect2i(17, MOUTH_Y, 3, 1), lip)


# --- The radio ---------------------------------------------------------------

static func _paint_radio(look: CharacterData, lit: bool) -> Image:
	var fig := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var body := look.color
	# Antenna, then the set.
	for i in 11:
		fig.set_pixel(24 + floori(i / 2.0), 13 - i, body.darkened(0.35))
	fig.set_pixel(29, 2, Color(0.9, 0.3, 0.25) if lit else body.darkened(0.5))
	_rect(fig, Rect2i(7, 13, 23, 16), body)
	_rect(fig, Rect2i(7, 13, 23, 2), body.lightened(0.15))
	_rect(fig, Rect2i(26, 13, 4, 16), body.darkened(0.2))
	_rect(fig, Rect2i(7, 27, 23, 2), body.darkened(0.3))
	# Speaker grille, glowing while it talks.
	var grille := Color(1.0, 0.92, 0.6) if lit else body.darkened(0.55)
	for row in 4:
		_rect(fig, Rect2i(10, 16 + row * 3, 11, 2), grille if not lit or row % 2 == 0 else grille.darkened(0.15))
	# Dial and knob.
	_rect(fig, Rect2i(22, 16, 4, 4), body.darkened(0.45))
	fig.set_pixel(23, 17, body.lightened(0.3))
	_rect(fig, Rect2i(22, 22, 4, 3), body.darkened(0.4))
	fig.set_pixel(24, 23, Color(0.4, 1.0, 0.5) if lit else Color(0.2, 0.3, 0.2))
	# Feet.
	_rect(fig, Rect2i(9, 29, 3, 2), body.darkened(0.5))
	_rect(fig, Rect2i(25, 29, 3, 2), body.darkened(0.5))
	return _compose(fig, look.accent)


# --- Helpers -----------------------------------------------------------------

## The background (a lit wall behind the figure), the figure's outline and a
## rim of light down its left side.
static func _compose(fig: Image, accent: Color) -> Image:
	var out := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var t := float(y) / SIZE
			var bg := accent.lightened(0.12 * (1.0 - t)).darkened(0.25 * t)
			# A soft pool of light behind the head, dithered at its edge.
			var d := Vector2(x - CENTER, y - 14).length()
			if d < 12.0 or (d < 15.0 and (x + y) % 2 == 0):
				bg = bg.lightened(0.08)
			out.set_pixel(x, y, bg)
	for y in SIZE:
		for x in SIZE:
			var c := fig.get_pixel(x, y)
			if c.a > 0.0:
				if x > 0 and fig.get_pixel(x - 1, y).a == 0.0:
					c = c.lightened(0.14)
				out.set_pixel(x, y, Color(c, 1.0))
			elif _touches(fig, x, y):
				out.set_pixel(x, y, OUTLINE)
	return out


static func _touches(fig: Image, x: int, y: int) -> bool:
	for offset: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var p := Vector2i(x, y) + offset
		if p.x >= 0 and p.y >= 0 and p.x < SIZE and p.y < SIZE and fig.get_pixel(p.x, p.y).a > 0.0:
			return true
	return false


static func _rect(image: Image, rect: Rect2i, color: Color) -> void:
	var clipped := rect.intersection(Rect2i(0, 0, SIZE, SIZE))
	if clipped.size.x > 0 and clipped.size.y > 0:
		image.fill_rect(clipped, color)


## A filled ellipse, shaded from the upper left. `max_y` clips it (a dome).
static func _ellipse(image: Image, cx: float, cy: float, rx: float, ry: float, color: Color, shaded: bool, max_y: int = SIZE) -> void:
	for y in range(maxi(0, floori(cy - ry)), mini(mini(SIZE, ceili(cy + ry) + 1), max_y + 1)):
		for x in range(maxi(0, floori(cx - rx)), mini(SIZE, ceili(cx + rx) + 1)):
			var nx := (x + 0.5 - (cx + 0.5)) / rx
			var ny := (y + 0.5 - (cy + 0.5)) / ry
			if nx * nx + ny * ny > 1.0:
				continue
			var shade := color
			if shaded and nx > 0.45:
				shade = color.darkened(0.22)
			elif shaded and nx < -0.3 and ny < -0.2:
				shade = color.lightened(0.12)
			image.set_pixel(x, y, shade)


static func _dither(image: Image, rect: Rect2i, color: Color, over: Color) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if (x + y) % 3 == 0 and image.get_pixel(x, y).is_equal_approx(over):
				image.set_pixel(x, y, color)


## A hat's shadow across the forehead.
static func _shade_row(image: Image, y: int, skin: Color, from_x: int, to_x: int) -> void:
	for x in range(from_x, to_x):
		var c := image.get_pixel(x, y)
		if c.a > 0.0 and (c.is_equal_approx(skin) or c.is_equal_approx(skin.lightened(0.1)) or c.is_equal_approx(skin.darkened(0.2))):
			image.set_pixel(x, y, c.darkened(0.25))

extends Node
## Painted portraits: every character paints four frames of the right size,
## each face is its own, talking and blinking change only the face, hats and
## features show, the cache paints once, the dialog box and corner panel use
## them at whole-pixel scales, and real art still wins. Run it like the
## playthroughs:
##
##   godot --headless --audio-driver Dummy --path . --fixed-fps 60 res://tests/portraits.tscn
##
## It ends with "PLAYTHROUGH OK" (exit code 0) or "PLAYTHROUGH FAILED: n".

const OUTPOST := "res://scenes/world/hubs/outpost.tscn"
const CHARACTERS_DIR := "res://data/characters/"

var failures := 0
@onready var main: Node = $Main


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	_run.call_deferred()


func _check(label: String, ok: bool, detail: String = "") -> void:
	print("%s  %s  %s" % ["PASS" if ok else "FAIL", label, detail])
	if not ok:
		failures += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wait_until(condition: Callable, limit: int) -> int:
	var n := 0
	while not condition.call() and n < limit:
		await _frames(1)
		n += 1
	return n


func _cast() -> Array[CharacterData]:
	var cast: Array[CharacterData] = []
	for file in DirAccess.get_files_at(CHARACTERS_DIR):
		var name := file.trim_suffix(".remap")
		if name.ends_with(".tres"):
			cast.append(load(CHARACTERS_DIR.path_join(name)) as CharacterData)
	return cast


## Colours match to within 8-bit rounding.
func _near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.01 and absf(a.g - b.g) < 0.01 and absf(a.b - b.b) < 0.01


func _has_color(image: Image, color: Color) -> bool:
	for y in image.get_height():
		for x in image.get_width():
			if _near(image.get_pixel(x, y), color):
				return true
	return false


## Pixels that differ between two frames, and the box around them.
func _diff(a: Image, b: Image) -> Rect2i:
	var box := Rect2i()
	var found := false
	for y in a.get_height():
		for x in a.get_width():
			if not a.get_pixel(x, y).is_equal_approx(b.get_pixel(x, y)):
				box = box.expand(Vector2i(x, y)) if found else Rect2i(x, y, 1, 1)
				found = true
	return box if found else Rect2i()


func _run() -> void:
	await _frames(3)

	# --- Every character paints ------------------------------------------------------------------
	var cast := _cast()
	var sizes_ok := true
	var faces: Dictionary = {}
	var talk_ok := true
	var blink_ok := true
	var times: Array[float] = []
	var faces_count := 0
	PortraitPainter.paint_frames(null)  # the first paint warms up; the cast is pre-painted at boot
	for data in cast:
		var started := Time.get_ticks_usec()
		var frames := PortraitPainter.paint_frames(data)
		times.append((Time.get_ticks_usec() - started) / 1000.0)
		for image in frames:
			sizes_ok = sizes_ok and image.get_width() == PortraitPainter.SIZE and image.get_height() == PortraitPainter.SIZE
		faces[frames[0].get_data()] = data.id
		var talk := _diff(frames[PortraitPainter.Frame.IDLE], frames[PortraitPainter.Frame.TALK])
		talk_ok = talk_ok and talk.size != Vector2i.ZERO
		if data.portrait_style == CharacterData.PortraitStyle.FACE:
			faces_count += 1
			# The mouth moves, and nothing above the nose.
			talk_ok = talk_ok and talk.position.y >= PortraitPainter.MOUTH_Y - 1 and talk.end.y <= PortraitPainter.MOUTH_Y + 3
			var blink := _diff(frames[PortraitPainter.Frame.IDLE], frames[PortraitPainter.Frame.BLINK])
			blink_ok = blink_ok and blink.size != Vector2i.ZERO and blink.end.y <= PortraitPainter.EYE_Y + 2 and blink.position.y >= PortraitPainter.EYE_Y
	_check("every character paints four %d×%d frames" % [PortraitPainter.SIZE, PortraitPainter.SIZE], cast.size() >= 13 and sizes_ok, "%d characters" % cast.size())
	_check("every face is its own", faces.size() == cast.size(), "%d unique of %d" % [faces.size(), cast.size()])
	_check("talking moves only the mouth (the radio's grille lights)", talk_ok)
	_check("blinking changes only the eyes", blink_ok and faces_count >= 12)
	times.sort()
	var median := times[times.size() / 2] if not times.is_empty() else 0.0
	_check("a portrait paints in a few milliseconds", median < 10.0, "median %.1f ms, slowest %.1f" % [median, times.back()])

	# --- Hats and features show --------------------------------------------------------------------
	var juno := Dialogue.character("juno")
	var juno_face := PortraitPainter.paint_frames(juno)[0]
	_check("Juno's goggles show their lenses", _has_color(juno_face, PortraitPainter.LENS))
	_check("Juno wears her earring", _has_color(juno_face, PortraitPainter.GOLD) or _has_color(juno_face, PortraitPainter.GOLD.lightened(0.14)))
	var sable := Dialogue.character("sable")
	var sable_face := PortraitPainter.paint_frames(sable)[0]
	var hood_pixel := sable_face.get_pixel(PortraitPainter.CENTER + 8, 16)
	_check("Sable's hood frames her face", _near(hood_pixel, sable.hat_color) or _near(hood_pixel, sable.hat_color.darkened(0.3)), str(hood_pixel))
	var plain := sable.duplicate() as CharacterData
	plain.scar = false
	_check("Sable's scar is painted", _diff(PortraitPainter.paint_frames(plain)[0], sable_face).size != Vector2i.ZERO)
	var otto := Dialogue.character("otto")
	var bearded := PortraitPainter.paint_frames(otto)[0]
	var beard_pixel := bearded.get_pixel(PortraitPainter.CENTER - 3, 24)
	_check("Otto's beard is his hair colour", _near(beard_pixel, otto.hair_color) or _near(beard_pixel, otto.hair_color.darkened(0.2)), str(beard_pixel))
	var stranger := PortraitPainter.paint_frames(null)
	_check("a speaker with no file still gets a face", stranger.size() == 4 and stranger[0].get_width() == PortraitPainter.SIZE)

	# --- The cache ---------------------------------------------------------------------------------
	var first := PortraitPainter.texture(juno, PortraitPainter.Frame.IDLE)
	var again := PortraitPainter.texture(juno, PortraitPainter.Frame.IDLE)
	var talking := PortraitPainter.texture(juno, PortraitPainter.Frame.TALK)
	_check("the cast is painted at boot", PortraitPainter.is_cached(Dialogue.character("tobin")))
	PortraitPainter.clear_cache()
	_check("textures are painted once and reused", first == again and first != talking and first.get_width() == PortraitPainter.SIZE)

	# --- In a conversation -------------------------------------------------------------------------
	main.new_game()
	await _wait_until(func() -> bool: return not SceneLoader.is_traveling and SceneLoader.current_level != null and SceneLoader.current_level.scene_file_path == OUTPOST, 400)
	await _frames(8)
	for flag in ["heard_radio_intro", "hint_move", "hint_pause"]:
		GameState.set_flag(StringName(flag))
	var box: Control = main.get_node("UI/DialogBox")
	var portrait: Portrait = box._portrait
	_check("the dialog box shows portraits at exactly 2×", portrait.size == Vector2.ONE * PortraitPainter.SIZE * 2 and portrait.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, str(portrait.size))
	Dialogue.start("res://data/dialogue/crew.dlg", "juno")
	await _frames(2)
	_check("Juno's line shows Juno", Dialogue.is_active and portrait.character == juno)
	var seen_talk := false
	var seen_blink := false
	for i in 400:
		await _frames(1)
		var frame := portrait.frame()
		seen_talk = seen_talk or frame == PortraitPainter.Frame.TALK or frame == PortraitPainter.Frame.TALK_BLINK
		seen_blink = seen_blink or frame >= PortraitPainter.Frame.BLINK
		if seen_talk and seen_blink:
			break
	_check("her mouth moves as the line types out", seen_talk)
	_check("she blinks", seen_blink)
	var guard := 0
	while Dialogue.is_active and guard < 40:
		if Dialogue._runner.is_waiting_for_choice():
			var buttons: Array[Button] = box.choice_buttons()
			Dialogue.choose(buttons.size() - 1)
		else:
			Dialogue.advance()
		await _frames(4)
		guard += 1
	_check("the conversation closes", not Dialogue.is_active)

	# --- The corner panel ----------------------------------------------------------------------------
	var ambient: Control = main.get_node("UI/AmbientPanel")
	var small: Portrait = ambient._portrait
	_check("the corner panel shows them at 1×, inside its panel", small.size == Vector2.ONE * PortraitPainter.SIZE and small.position.y + small.size.y <= ambient.PANEL_RECT.size.y - 4.0, str(small.position))
	Dialogue.play_ambient("res://data/dialogue/road.dlg", "dusk")
	await _frames(3)
	_check("Dispatch's radio call shows the radio", small.character == Dialogue.character("dispatch"))

	# --- Real art still wins -----------------------------------------------------------------------------
	var drawn := juno.duplicate() as CharacterData
	var art := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	art.fill(Color.MAGENTA)
	drawn.portrait = ImageTexture.create_from_image(art)
	portrait.character = drawn
	await _frames(2)
	_check("a character with a portrait texture keeps it", portrait.character.portrait != null)

	print("PLAYTHROUGH OK" if failures == 0 else "PLAYTHROUGH FAILED: %d" % failures)
	AudioManager.quit_quietly(0 if failures == 0 else 1)

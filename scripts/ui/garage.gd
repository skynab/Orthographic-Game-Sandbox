extends Control
## Juno's garage, in two pages (switch with the map button: Tab or M, Back/View,
## or click a tab):
## - Upgrades: the Crawler's upgrade tree. Six branches (columns) of up to
##   three tiers; each box shows its level pips and cost, or what it still needs
##   (an earlier upgrade, a salvage part, Juno aboard).
## - Paint: the paint jobs (CrawlerPaint), with a side view of the Crawler in the
##   one you're looking at.
## Move with the stick, arrows or mouse; fit or paint with accept (A, E, Space,
## Enter) or a click; back out with cancel (B, Esc) or pause.
## The game is paused while it's open.

signal closed

const BRANCH_TITLES := {"drive": "DRIVE", "hull": "HULL", "fuel": "FUEL", "workshop": "WORKSHOP", "arms": "ARMS", "rig": "RIG"}
const PANEL := Rect2(20, 14, 600, 332)
const COLUMN_X := 36.0
const COLUMN_STEP := 96.0
const BOX_SIZE := Vector2(89, 40)
const ROW_Y := 58.0
const ROW_STEP := 58.0
const LOCKED := Color(0.3, 0.28, 0.3)
const OPEN := Color(0.62, 0.56, 0.5)
const DONE := Color(0.46, 0.72, 0.42)
const RED := Color(0.9, 0.42, 0.36)
const TABS := ["UPGRADES", "PAINT"]
const TAB_X := 210.0
const TAB_STEP := 92.0
const PAINT_ROW := Rect2(36, 50, 256, 26)
const PAINT_ROW_STEP := 30.0
## The side view: ground line, middle of the hull, pixels per metre.
const PREVIEW_GROUND := Vector2(462, 214)
const PREVIEW_SCALE := 50.0

enum Page { UPGRADES, PAINT }

## column -> Array of UpgradeData by tier
var grid: Array = []
var column := 0
var row := 0
## Last thing that happened ("Juno: ..." or why it couldn't be fitted).
var message := ""
var page := Page.UPGRADES
## The paint scheme in focus on the Paint page (index into CrawlerPaint.SCHEMES).
var paint_row := 0

var _font: Font


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_font = ThemeDB.fallback_font
	visible = false


## Open on the "upgrades" or "paint" page.
func open(start_page: String = "upgrades") -> void:
	grid.clear()
	for branch: String in Database.BRANCHES:
		var tiers: Array = []
		for upgrade in Database.upgrade_list():
			if upgrade.branch == branch:
				tiers.append(upgrade)
		grid.append(tiers)
	column = 0
	row = 0
	message = ""
	page = Page.PAINT if start_page == "paint" else Page.UPGRADES
	paint_row = maxi(_scheme_ids().find(CrawlerPaint.current()), 0)
	visible = true
	get_tree().paused = true
	queue_redraw()


func close() -> void:
	visible = false
	get_tree().paused = false
	closed.emit()


func selected() -> UpgradeData:
	if column < grid.size() and row < grid[column].size():
		return grid[column][row]
	return null


func set_page(to: Page) -> void:
	if page == to:
		return
	page = to
	message = ""
	AudioManager.play_sfx(&"ui_move")
	queue_redraw()


## The scheme in focus on the Paint page.
func selected_scheme() -> StringName:
	return _scheme_ids()[paint_row]


## Paint the Crawler in the scheme in focus. True if it was painted.
func paint() -> bool:
	var id := selected_scheme()
	var refusal := CrawlerPaint.refusal(id)
	if refusal.is_empty() and CrawlerPaint.buy(id):
		message = "Juno: " + str(CrawlerPaint.scheme(id).line)
		AudioManager.play_sfx(&"solved")
		queue_redraw()
		return true
	message = refusal
	AudioManager.play_sfx(&"dry_fire")
	queue_redraw()
	return false


func _scheme_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for entry: Dictionary in CrawlerPaint.SCHEMES:
		ids.append(entry.id)
	return ids


## Accept: fit an upgrade or paint, by page.
func _accept() -> void:
	if page == Page.PAINT:
		paint()
	else:
		fit()


## Try to fit the selected upgrade's next level.
func fit() -> bool:
	var upgrade := selected()
	if upgrade == null:
		return false
	var cost := GameState.upgrade_cost(upgrade.id)
	var missing := GameState.upgrade_missing(upgrade.id)
	if cost < 0:
		message = "Already fitted."
	elif not missing.is_empty():
		message = "Needs " + ", ".join(missing) + "."
	elif GameState.scrap < cost:
		message = "Juno: That's %d scrap. You've got %d." % [cost, GameState.scrap]
	elif GameState.buy_upgrade(upgrade.id):
		message = "Juno: " + upgrade.fitted_line if upgrade.fitted_line != "" else "Fitted."
		AudioManager.play_sfx(&"solved")
		queue_redraw()
		return true
	AudioManager.play_sfx(&"dry_fire")
	queue_redraw()
	return false


func _move(dx: int, dy: int) -> void:
	if page == Page.PAINT:
		if dy == 0:
			return
		paint_row = wrapi(paint_row + dy, 0, CrawlerPaint.SCHEMES.size())
		message = ""
		AudioManager.play_sfx(&"ui_move")
		queue_redraw()
		return
	column = wrapi(column + dx, 0, grid.size())
	row = clampi(row + dy, 0, maxi(grid[column].size() - 1, 0))
	message = ""
	AudioManager.play_sfx(&"ui_move")
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var clicked: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if clicked:
		var tab := _tab_at(get_local_mouse_position())
		if tab >= 0:
			set_page(Page.PAINT if tab == 1 else Page.UPGRADES)
			accept_event()
			return
	if page == Page.PAINT and (event is InputEventMouseMotion or clicked):
		var at := _paint_row_at(get_local_mouse_position())
		if at >= 0 and at != paint_row:
			paint_row = at
			message = ""
			queue_redraw()
		if clicked and at >= 0:
			paint()
		accept_event()
		return
	if event is InputEventMouseMotion or clicked:
		var hit := _box_at(get_local_mouse_position())
		if hit.x >= 0 and (hit.x != column or hit.y != row):
			column = hit.x
			row = hit.y
			message = ""
			queue_redraw()
		if event is InputEventMouseButton and hit.x >= 0:
			fit()
		accept_event()
		return
	if not event.is_pressed() or event.is_echo() and not event.is_action("ui_left") and not event.is_action("ui_right") and not event.is_action("ui_up") and not event.is_action("ui_down"):
		return
	if event.is_action("ui_cancel") or event.is_action("pause"):
		close()
	elif event.is_action("map"):
		set_page(Page.PAINT if page == Page.UPGRADES else Page.UPGRADES)
	elif event.is_action("ui_accept") or event.is_action("advance_dialog"):
		_accept()  # A / E / Space / Enter; B (ui_cancel) backs out
	elif event.is_action("ui_left") or event.is_action("move_left"):
		_move(-1, 0)
	elif event.is_action("ui_right") or event.is_action("move_right"):
		_move(1, 0)
	elif event.is_action("ui_up") or event.is_action("move_up"):
		_move(0, -1)
	elif event.is_action("ui_down") or event.is_action("move_down"):
		_move(0, 1)
	else:
		return
	accept_event()


func _box_rect(c: int, r: int) -> Rect2:
	return Rect2(Vector2(COLUMN_X + c * COLUMN_STEP, ROW_Y + r * ROW_STEP), BOX_SIZE)


func _tab_rect(index: int) -> Rect2:
	return Rect2(TAB_X + index * TAB_STEP, 20, 84, 17)


func _tab_at(point: Vector2) -> int:
	for i in TABS.size():
		if _tab_rect(i).has_point(point):
			return i
	return -1


func _paint_row_rect(index: int) -> Rect2:
	return Rect2(PAINT_ROW.position + Vector2(0, index * PAINT_ROW_STEP), PAINT_ROW.size)


func _paint_row_at(point: Vector2) -> int:
	for i in CrawlerPaint.SCHEMES.size():
		if _paint_row_rect(i).has_point(point):
			return i
	return -1


func _box_at(point: Vector2) -> Vector2i:
	for c in grid.size():
		for r in grid[c].size():
			if _box_rect(c, r).has_point(point):
				return Vector2i(c, r)
	return Vector2i(-1, -1)


func _draw() -> void:
	if not visible:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.04, 0.6))
	draw_rect(PANEL, Color(DialogStyle.BG, 1.0))  # opaque: toasts underneath stay hidden
	draw_rect(PANEL, DialogStyle.BORDER, false, 1.0)
	_text(Vector2(36, 32), "JUNO'S GARAGE", 12, DialogStyle.HIGHLIGHT)
	_text(Vector2(604, 32), "Scrap %d" % GameState.scrap, 10, DialogStyle.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	_draw_tabs()
	if page == Page.PAINT:
		_draw_paint()
		return
	for c in grid.size():
		_text(Vector2(COLUMN_X + c * COLUMN_STEP, 50), BRANCH_TITLES.get(Database.BRANCHES[c], ""), 8, DialogStyle.DIM_TEXT)
		for r in grid[c].size():
			var upgrade: UpgradeData = grid[c][r]
			var rect := _box_rect(c, r)
			if r > 0:
				var above := _box_rect(c, r - 1)
				var link := DONE if GameState.upgrade_level(grid[c][r - 1].id) > 0 else LOCKED
				draw_line(Vector2(above.get_center().x, above.end.y), Vector2(rect.get_center().x, rect.position.y), link, 2.0)
			_draw_box(upgrade, rect, c == column and r == row)
	_draw_info()


func _draw_box(upgrade: UpgradeData, rect: Rect2, focused: bool) -> void:
	var level := GameState.upgrade_level(upgrade.id)
	var cost := GameState.upgrade_cost(upgrade.id)
	var missing := GameState.upgrade_missing(upgrade.id)
	var border := DONE if cost < 0 else (OPEN if missing.is_empty() else LOCKED)
	draw_rect(rect, Color(0.12, 0.11, 0.15) if missing.is_empty() or cost < 0 else Color(0.07, 0.07, 0.09))
	draw_rect(rect, DialogStyle.HIGHLIGHT if focused else border, false, 2.0 if focused else 1.0)
	var name_color := DialogStyle.TEXT if missing.is_empty() or cost < 0 else DialogStyle.DIM_TEXT
	_text(rect.position + Vector2(5, 13), upgrade.display_name, 9, name_color)
	for i in upgrade.max_level():
		var pip := Rect2(rect.position + Vector2(5 + i * 9, 20), Vector2(6, 6))
		if i < level:
			draw_rect(pip, DONE)
		else:
			draw_rect(pip, border, false, 1.0)
	var status := ""
	var status_color := DialogStyle.TEXT
	if cost < 0:
		status = "FITTED"
		status_color = DONE
	elif not missing.is_empty():
		status = "LOCKED"
		status_color = LOCKED.lightened(0.3)
	else:
		status = "%d scrap" % cost
		status_color = DialogStyle.HIGHLIGHT if GameState.scrap >= cost else RED
	_text(Vector2(rect.end.x - 5, rect.position.y + 35), status, 8, status_color, HORIZONTAL_ALIGNMENT_RIGHT)
	if upgrade.part != &"" and level == 0:
		var has_part := GameState.item_count(upgrade.part) > 0
		_text(rect.position + Vector2(5, 35), "+ part", 8, DONE if has_part else DialogStyle.DIM_TEXT)


func _draw_info() -> void:
	var upgrade := selected()
	if upgrade == null:
		return
	var top := 236.0
	draw_line(Vector2(PANEL.position.x + 8, top - 6), Vector2(PANEL.end.x - 8, top - 6), DialogStyle.BORDER.darkened(0.4), 1.0)
	var level := GameState.upgrade_level(upgrade.id)
	_text(Vector2(36, top + 8), "%s   %d/%d" % [upgrade.display_name, level, upgrade.max_level()], 10, DialogStyle.HIGHLIGHT)
	draw_multiline_string(_font, Vector2(36, top + 24), upgrade.description, HORIZONTAL_ALIGNMENT_LEFT, 560, 9, -1, DialogStyle.TEXT)
	var cost := GameState.upgrade_cost(upgrade.id)
	var missing := GameState.upgrade_missing(upgrade.id)
	var status := ""
	var color := DialogStyle.DIM_TEXT
	if cost < 0:
		status = "Fully fitted."
	elif not missing.is_empty():
		status = "Needs: " + ", ".join(missing)
		color = RED
	else:
		var key := "A" if InputMode.using_gamepad else Settings.label(&"interact", false)
		status = "[%s] Fit level %d for %d scrap" % [key, level + 1, cost] if GameState.scrap >= cost else "Level %d costs %d scrap. You have %d." % [level + 1, cost, GameState.scrap]
		color = DialogStyle.TEXT if GameState.scrap >= cost else RED
	_text(Vector2(36, top + 60), status, 9, color)
	if message != "":
		_text(Vector2(36, top + 76), message, 9, DONE if message.begins_with("Juno:") and not message.contains("scrap. You've got") else RED)
	var back := "B" if InputMode.using_gamepad else "Esc"
	_text(Vector2(604, PANEL.end.y - 6), "[%s] Back" % back, 8, DialogStyle.DIM_TEXT, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_tabs() -> void:
	for i in TABS.size():
		var rect := _tab_rect(i)
		var active := i == page
		draw_rect(rect, Color(0.12, 0.11, 0.15) if active else Color(0.07, 0.07, 0.09))
		draw_rect(rect, DialogStyle.HIGHLIGHT if active else DialogStyle.BORDER.darkened(0.3), false, 1.0)
		_text(Vector2(rect.get_center().x - _font.get_string_size(TABS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x * 0.5, rect.position.y + 12), TABS[i], 9,
				DialogStyle.HIGHLIGHT if active else DialogStyle.DIM_TEXT)
	var key := "Back" if InputMode.using_gamepad else Settings.label(&"map", false)
	_text(Vector2(TAB_X + TABS.size() * TAB_STEP, 32), "[%s] switch" % key, 8, DialogStyle.DIM_TEXT)


func _draw_paint() -> void:
	var wearing := CrawlerPaint.current()
	for i in CrawlerPaint.SCHEMES.size():
		var entry: Dictionary = CrawlerPaint.SCHEMES[i]
		var id: StringName = entry.id
		var rect := _paint_row_rect(i)
		var unlocked := CrawlerPaint.is_unlocked(id)
		var focused := i == paint_row
		draw_rect(rect, Color(0.12, 0.11, 0.15) if unlocked else Color(0.07, 0.07, 0.09))
		var border := DONE if id == wearing else (OPEN if unlocked else LOCKED)
		draw_rect(rect, DialogStyle.HIGHLIGHT if focused else border, false, 2.0 if focused else 1.0)
		var swatch_x := rect.position.x + 5
		for color: Color in [entry.body, entry.cab, entry.trim, entry.get("stripe", CrawlerPaint.NO_STRIPE)]:
			if color.a > 0.0:
				draw_rect(Rect2(swatch_x, rect.position.y + 8, 9, 10), color if unlocked else color.darkened(0.6))
				swatch_x += 11
		_text(rect.position + Vector2(52, 17), entry.name, 9, DialogStyle.TEXT if unlocked else DialogStyle.DIM_TEXT)
		var status := ""
		var status_color := DialogStyle.TEXT
		if id == wearing:
			status = "WEARING"
			status_color = DONE
		elif not unlocked:
			status = "LOCKED"
			status_color = LOCKED.lightened(0.3)
		elif CrawlerPaint.cost(id) == 0:
			status = "FREE"
			status_color = DONE
		else:
			status = "%d scrap" % CrawlerPaint.cost(id)
			status_color = DialogStyle.HIGHLIGHT if GameState.scrap >= CrawlerPaint.cost(id) else RED
		_text(Vector2(rect.end.x - 5, rect.position.y + 17), status, 8, status_color, HORIZONTAL_ALIGNMENT_RIGHT)
	var focus := CrawlerPaint.scheme(selected_scheme())
	draw_rect(Rect2(304, 50, 300, 206), Color(0.09, 0.09, 0.12))
	draw_rect(Rect2(304, 50, 300, 206), DialogStyle.BORDER.darkened(0.4), false, 1.0)
	draw_crawler(PREVIEW_GROUND, PREVIEW_SCALE, focus)
	_text(Vector2(316, 66), focus.name, 10, DialogStyle.HIGHLIGHT)
	var top := 272.0
	draw_line(Vector2(PANEL.position.x + 8, top - 6), Vector2(PANEL.end.x - 8, top - 6), DialogStyle.BORDER.darkened(0.4), 1.0)
	draw_multiline_string(_font, Vector2(36, top + 10), focus.blurb, HORIZONTAL_ALIGNMENT_LEFT, 560, 9, -1, DialogStyle.TEXT)
	var id: StringName = focus.id
	var refusal := CrawlerPaint.refusal(id)
	var status := ""
	var color := DialogStyle.DIM_TEXT
	if id == wearing:
		status = "She's wearing it. The tread marks stay red whatever the paint."
	elif not CrawlerPaint.is_unlocked(id):
		status = refusal
		color = RED
	else:
		var key := "A" if InputMode.using_gamepad else Settings.label(&"interact", false)
		var price := CrawlerPaint.cost(id)
		status = ("[%s] Paint it for %d scrap" % [key, price] if price > 0 else "[%s] Paint it (free)" % key) if refusal.is_empty() else refusal
		color = DialogStyle.TEXT if refusal.is_empty() else RED
	_text(Vector2(36, top + 38), status, 9, color)
	if message != "":
		_text(Vector2(36, top + 54), message, 9, DONE if message.begins_with("Juno:") and not message.contains("scrap. You've got") else RED)
	var back := "B" if InputMode.using_gamepad else "Esc"
	_text(Vector2(604, PANEL.end.y - 6), "[%s] Back" % back, 8, DialogStyle.DIM_TEXT, HORIZONTAL_ALIGNMENT_RIGHT)


## A side view of the Crawler in `scheme` (CrawlerPaint), front to the right:
## `ground` is the ground under the middle of the hull, `scale` pixels per metre.
func draw_crawler(ground: Vector2, scale: float, scheme: Dictionary) -> void:
	# Model space (crawler_model.tscn): z runs back (+) to front (-), y up.
	var to_screen := func(z: float, y: float) -> Vector2: return ground + Vector2(-z * scale, -y * scale)
	var part := func(z0: float, z1: float, y0: float, y1: float, color: Color) -> void:
		var a: Vector2 = to_screen.call(z1, y1)
		var b: Vector2 = to_screen.call(z0, y0)
		var rect := Rect2(a, b - a).abs()
		draw_rect(rect, color)
		draw_rect(Rect2(rect.position, Vector2(rect.size.x, maxf(scale * 0.06, 2.0))), color.lightened(0.18))
	draw_line(ground + Vector2(-2.4 * scale, 0), ground + Vector2(2.4 * scale, 0), Color(0.3, 0.45, 0.25), 2.0)
	var trim: Color = scheme.trim
	part.call(-1.75, 1.75, 0.45, 0.65, trim)  # skirt
	part.call(-1.8, 1.8, 0.5, 1.4, scheme.body)  # hull
	part.call(-2.03, -1.78, 0.55, 0.85, trim)  # bumper
	part.call(0.5, 1.3, 1.4, 2.0, Color(0.62, 0.44, 0.26))  # cargo
	part.call(0.8, 1.5, 1.4, 1.9, Color(0.62, 0.44, 0.26).darkened(0.12))
	part.call(-1.5, -0.2, 1.4, 2.2, scheme.cab)  # cab
	part.call(-1.42, -0.92, 1.72, 2.06, Color(0.16, 0.2, 0.25))  # side window
	part.call(-0.28, -0.12, 1.4, 2.5, trim)  # exhaust
	var stripe: Color = scheme.get("stripe", CrawlerPaint.NO_STRIPE)
	if stripe.a > 0.0:
		part.call(-1.8, 1.8, 0.98, 1.12, stripe)
	if scheme.get("bird", false):
		var at: Vector2 = to_screen.call(-0.6, 1.88)
		var wing := scale * 0.2
		draw_polyline(PackedVector2Array([at + Vector2(-wing, -wing * 0.45), at, at + Vector2(wing, -wing * 0.45)]), CrawlerPaint.TERN_INK, 2.0)
	var lamp: Vector2 = to_screen.call(-1.82, 1.0)
	draw_rect(Rect2(lamp - Vector2(2, 3), Vector2(4, 6)), Color(1.0, 0.92, 0.6))
	for z in [-1.2, 0.0, 1.2]:
		var hub: Vector2 = to_screen.call(z, 0.45)
		draw_circle(hub, 0.45 * scale, Color(0.13, 0.12, 0.13))
		draw_circle(hub, 0.16 * scale, Color(0.55, 0.53, 0.5))
	# The tracks behind: red, whatever the paint.
	var back: Vector2 = to_screen.call(1.9, 0.0)
	draw_line(back + Vector2(0, 2), back + Vector2(-0.9 * scale, 2), TreadMarks.CRAWLER_COLOR, 3.0)


func _text(at: Vector2, text: String, font_size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	if align == HORIZONTAL_ALIGNMENT_RIGHT:
		at.x -= _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

extends Control
## Juno's garage: the Crawler's upgrade tree. Six branches (columns) of up to
## three tiers; each box shows its level pips and cost, or what it still needs (an
## earlier upgrade, a salvage part, Juno aboard). Move with the stick, arrows
## or mouse; fit with accept (A, E, Space, Enter) or a click; back out with
## cancel (B, Esc) or pause.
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

## column -> Array of UpgradeData by tier
var grid: Array = []
var column := 0
var row := 0
## Last thing that happened ("Juno: ..." or why it couldn't be fitted).
var message := ""

var _font: Font


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_font = ThemeDB.fallback_font
	visible = false


func open() -> void:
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
	column = wrapi(column + dx, 0, grid.size())
	row = clampi(row + dy, 0, maxi(grid[column].size() - 1, 0))
	message = ""
	AudioManager.play_sfx(&"ui_move")
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseMotion or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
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
	elif event.is_action("ui_accept") or event.is_action("advance_dialog"):
		fit()  # A / E / Space / Enter; B (ui_cancel) backs out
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


func _text(at: Vector2, text: String, font_size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	if align == HORIZONTAL_ALIGNMENT_RIGHT:
		at.x -= _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

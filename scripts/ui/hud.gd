extends Control
## Drawn directly in the 640x360 canvas, polling the scene each frame:
## - on foot: health pips, ammo bar, med-kits; wave counter and announcements
## - driving: fuel and hull gauges, speed and ground type, warnings, and labels
##   for the overworld's stops (pointing from the screen edge when off-screen)

const HEALTH_COLOR := Color(0.92, 0.32, 0.3)
const AMMO_COLOR := Color(1.0, 0.86, 0.4)
const KIT_COLOR := Color(0.45, 0.9, 0.55)
const EMPTY_COLOR := Color(0.16, 0.14, 0.2)
const BORDER_COLOR := Color(0.05, 0.04, 0.08)
const BANNER_TIME := 2.2
const FUEL_COLOR := Color(1.0, 0.72, 0.3)
const HULL_COLOR := Color(0.66, 0.74, 0.82)
const STOP_COLOR := Color(1.0, 0.95, 0.8)
## Freight: the cargo list, and stops you're carrying something to.
const FREIGHT_COLOR := Color(0.98, 0.62, 0.28)
## Keep stop markers this far inside the screen edge.
const EDGE_MARGIN := 18.0
const TOAST_TIME := 3.0
const MAX_TOASTS := 5

var _font: Font
var _banner_text := ""
var _banner_left := 0.0
var _seen_serial := -1
## Each: {text, time_left}
var _toasts: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_font = ThemeDB.fallback_font
	EventBus.toast.connect(_on_toast)
	EventBus.level_changed.connect(func(_level: Node) -> void: _banner_left = 0.0)


func _on_toast(text: String) -> void:
	_toasts.append({"text": text, "time_left": TOAST_TIME})
	AudioManager.play_sfx(&"toast", -8.0, 1.0, 0.0)
	while _toasts.size() > MAX_TOASTS:
		_toasts.pop_front()


func _process(delta: float) -> void:
	var director := get_tree().get_first_node_in_group("wave_director") as WaveDirector
	if director and director.banner_serial != _seen_serial:
		_seen_serial = director.banner_serial
		_banner_text = director.banner
		_banner_left = BANNER_TIME
	_banner_left -= delta
	for toast in _toasts:
		toast.time_left -= delta
	_toasts = _toasts.filter(func(toast: Dictionary) -> bool: return toast.time_left > 0.0)
	queue_redraw()


func _draw() -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player:
		_draw_health(player)
		_draw_ammo(player)
		_draw_medkits(player)
		_draw_scrap(Vector2(8, 54))
		if player.health.is_dead():
			_draw_centered("YOU DIED", 172.0, 24, HEALTH_COLOR)

	var crawler := get_tree().get_first_node_in_group("crawler") as Crawler
	if crawler:
		_draw_crawler(crawler)
		_draw_scrap(Vector2(8, 54))
		_draw_stops()
		if not Dialogue.is_active:
			_draw_cargo(Vector2(8, 66 + 11 * _objective_lines() + 8))
	_draw_toasts()
	_draw_boss()
	if not Dialogue.is_active and (player or crawler):
		_draw_objective(Vector2(8, 66))

	var director := get_tree().get_first_node_in_group("wave_director") as WaveDirector
	if director:
		if director.wave > 0:
			_draw_centered("WAVE %d/%d" % [director.wave, director.waves.size()], 16.0, 10, Color(1, 1, 1, 0.8))
		if _banner_left > 0.0 and _banner_text != "":
			_draw_centered(_banner_text, 120.0, 20, Color(1, 0.95, 0.85))
		# Not while E means something else (e.g. "Drive" at the parked Crawler).
		if director.is_finished() and director.allow_rematch and not (player and player.focused_interactable):
			_draw_centered("Press %s to fight again" % Settings.label(&"interact", InputMode.using_gamepad), 145.0, 10, Color(1, 1, 1, 0.85))


## The current job's next step, under the stats: the newest active main job,
## or else any active job.
func _draw_objective(at: Vector2) -> void:
	var step := current_objective()
	if step.is_empty():
		return
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -6), at + Vector2(4, -3), at + Vector2(0, 0)]), AMMO_COLOR)
	var lines := _wrap(step, 210.0, 9)
	for i in mini(lines.size(), 3):
		var pos := at + Vector2(8, i * 11)
		draw_string(_font, pos + Vector2(1, 1), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 9, BORDER_COLOR)
		draw_string(_font, pos, lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1, 1, 1, 0.85))


## The road clock beside the gauges: "Day 2  21:40  Night".
func clock_text() -> String:
	return "Day %d  %s  %s" % [GameState.day, DayCycle.clock_text(), DayCycle.phase_name()]


func _objective_lines() -> int:
	var step := current_objective()
	return 0 if step.is_empty() else mini(_wrap(step, 210.0, 9).size(), 3)


## Freight on the deck: where each crate goes and what it pays now.
func _draw_cargo(at: Vector2) -> void:
	if GameState.cargo.is_empty():
		return
	draw_string(_font, at + Vector2(1, 1), "CARGO", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, BORDER_COLOR)
	draw_string(_font, at, "CARGO", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, FREIGHT_COLOR)
	for i in GameState.cargo.size():
		var crate: Dictionary = GameState.cargo[i]
		var line := "%s > %s  %d" % [crate.goods, Freight.stop_name(crate.to), Freight.pay_now(crate)]
		if crate.get("fragile", false):
			line += "  (%d%%)" % roundi(float(crate.condition) * 100.0)
		var pos := at + Vector2(0, 11 * (i + 1))
		draw_rect(Rect2(pos + Vector2(0, -6), Vector2(5, 5)), FREIGHT_COLOR)
		draw_string(_font, pos + Vector2(9, 1), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, BORDER_COLOR)
		draw_string(_font, pos + Vector2(8, 0), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1, 1, 1, 0.85))


func _is_freight_stop(stop: PointOfInterest) -> bool:
	for crate in GameState.cargo:
		if str(crate.to) == stop.exit_spawn:
			return true
	return false


func current_objective() -> String:
	var best := ""
	var best_main := false
	for id in GameState.quests:
		if not GameState.is_quest_active(id):
			continue
		var data := Database.quest(id)
		if data == null or GameState.quest_stage(id) >= data.stages.size():
			continue
		if best.is_empty() or (data.main and not best_main) or data.main == best_main:
			best = data.stages[GameState.quest_stage(id)]
			best_main = data.main
	return best


func _wrap(text: String, width: float, font_size: int) -> PackedStringArray:
	var lines := PackedStringArray()
	var line := ""
	for word in text.split(" "):
		var candidate := word if line.is_empty() else line + " " + word
		if _font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width and not line.is_empty():
			lines.append(line)
			line = word
		else:
			line = candidate
	if not line.is_empty():
		lines.append(line)
	return lines


## A health bar along the bottom for an awake boss (group "boss").
func _draw_boss() -> void:
	var boss := get_tree().get_first_node_in_group("boss") as Enemy
	if boss == null or not boss.is_awake() or Dialogue.is_active:
		return
	var bar := Rect2(170, 334, 300, 6)
	_draw_centered(boss.display_name, 328.0, 9, Color(1, 0.9, 0.8))
	draw_rect(bar.grow(1), BORDER_COLOR)
	draw_rect(bar, EMPTY_COLOR)
	var fraction := float(boss.health.health) / boss.health.max_health
	draw_rect(Rect2(bar.position, Vector2(roundf(bar.size.x * fraction), bar.size.y)), Color(0.95, 0.42, 0.25))


func _draw_scrap(at: Vector2) -> void:
	draw_string(_font, at, "SCRAP %d" % GameState.scrap, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, AMMO_COLOR)


## Recent messages, right-aligned under the radio panel; they fade at the end.
func _draw_toasts() -> void:
	var y := 96.0
	for toast in _toasts:
		var alpha := clampf(float(toast.time_left) / 0.5, 0.0, 1.0)
		var text: String = toast.text
		var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		var at := Vector2(size.x - 10.0 - width, y).round()
		# A dark plate, so toasts read over the stop markers along the screen edge.
		draw_rect(Rect2(at + Vector2(-4, -9), Vector2(width + 8, 12)), Color(0.05, 0.05, 0.08, 0.8 * alpha))
		draw_string(_font, at + Vector2(1, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(BORDER_COLOR, alpha))
		draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(STOP_COLOR, alpha))
		y += 13.0


func _draw_crawler(crawler: Crawler) -> void:
	var blink := fmod(Time.get_ticks_msec() / 1000.0, 0.6) < 0.35
	var fuel := GameState.crawler_fuel / GameState.crawler_max_fuel
	var hull := GameState.crawler_hull / GameState.crawler_max_hull
	_draw_gauge("FUEL", Vector2(8, 8), fuel, FUEL_COLOR, fuel < 0.25 and blink)
	_draw_gauge("HULL", Vector2(8, 20), hull, HULL_COLOR, hull < 0.25 and blink)
	var ground: String = Terrain.get_params(crawler.terrain).name
	draw_string(_font, Vector2(8, 42), "%d km/h  %s" % [roundi(crawler.speed() * 3.6), ground],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1, 1, 1, 0.85))
	draw_string(_font, Vector2(132, 18), clock_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1, 1, 1, 0.75))
	if GameState.crawler_fuel <= 0.0:
		_draw_centered("OUT OF FUEL", 60.0, 12, HEALTH_COLOR if blink else FUEL_COLOR)
	elif GameState.crawler_hull <= 0.0:
		_draw_centered("HULL WRECKED", 60.0, 12, HEALTH_COLOR if blink else HULL_COLOR)


func _draw_gauge(label: String, at: Vector2, fraction: float, color: Color, warn: bool) -> void:
	draw_string(_font, at + Vector2(0, 7), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1, 1, 1, 0.8))
	var bar := Rect2(at + Vector2(28, 0), Vector2(90, 7))
	draw_rect(bar.grow(1), HEALTH_COLOR if warn else BORDER_COLOR)
	draw_rect(bar, EMPTY_COLOR)
	draw_rect(Rect2(bar.position, Vector2(roundf(bar.size.x * clampf(fraction, 0.0, 1.0)), bar.size.y)), color)


## Names over the overworld's stops; off-screen ones get a pointer at the edge.
func _draw_stops() -> void:
	var cam := get_tree().get_first_node_in_group("pixel_camera") as PixelCamera
	var view := cam.get_viewport().get_parent() as PixelView if cam else null
	if cam == null or view == null:
		return
	var crawler := get_tree().get_first_node_in_group("crawler") as Node3D
	var bounds := Rect2(Vector2.ZERO, size).grow(-EDGE_MARGIN)
	for node in get_tree().get_nodes_in_group("poi"):
		var stop := node as PointOfInterest
		var at := cam.unproject_position(stop.global_position + Vector3.UP * 5.0) + view.global_position
		var freight := _is_freight_stop(stop)
		var color := FREIGHT_COLOR if freight else STOP_COLOR
		if bounds.has_point(at):
			_draw_label(stop.display_name, at, color)
			if freight:
				_draw_crate_mark(at, stop.display_name, 9)
			continue
		var center := bounds.get_center()
		var direction := (at - center).normalized()
		var edge := _edge_point(bounds, center, direction)
		var distance := roundi(crawler.global_position.distance_to(stop.global_position)) if crawler else 0
		_draw_arrow(edge, direction, color)
		var text := "%s %dm" % [stop.display_name, distance]
		var text_size := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8)
		var label_at := (edge - direction * 14.0).clamp(bounds.position + text_size / 2.0, bounds.end - text_size / 2.0)
		_draw_label(text, label_at, color, 8)
		if freight:
			_draw_crate_mark(label_at, text, 8)


## A little crate left of a stop's label: you're carrying freight there.
func _draw_crate_mark(center: Vector2, text: String, font_size: int) -> void:
	var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var corner := (center + Vector2(-width / 2.0 - 9.0, -4.0)).round()
	draw_rect(Rect2(corner + Vector2(1, 1), Vector2(6, 6)), BORDER_COLOR)
	draw_rect(Rect2(corner, Vector2(6, 6)), FREIGHT_COLOR)


func _edge_point(bounds: Rect2, from: Vector2, direction: Vector2) -> Vector2:
	var half := bounds.size / 2.0
	var tx := half.x / absf(direction.x) if absf(direction.x) > 0.001 else INF
	var tz := half.y / absf(direction.y) if absf(direction.y) > 0.001 else INF
	return from + direction * minf(tx, tz)


func _draw_arrow(tip: Vector2, direction: Vector2, color: Color = STOP_COLOR) -> void:
	var side := Vector2(-direction.y, direction.x)
	var points := PackedVector2Array([tip, tip - direction * 8.0 + side * 4.0, tip - direction * 8.0 - side * 4.0])
	draw_colored_polygon(points, color)


func _draw_label(text: String, center: Vector2, color: Color, font_size: int = 9) -> void:
	var text_size := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var pos := (center - Vector2(text_size.x / 2.0, -text_size.y / 4.0)).round()
	draw_string(_font, pos + Vector2(1, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, BORDER_COLOR)
	draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw_health(player: Player) -> void:
	for i in player.health.max_health:
		var rect := Rect2(8 + i * 13, 8, 10, 10)
		draw_rect(rect.grow(1), BORDER_COLOR)
		draw_rect(rect, HEALTH_COLOR if i < player.health.health else EMPTY_COLOR)


func _draw_ammo(player: Player) -> void:
	var dry := player.input_buffer.time - player.last_dry_fire < 0.3
	for i in ceili(player.max_ammo):
		var rect := Rect2(8 + i * 25, 23, 22, 5)
		draw_rect(rect.grow(1), HEALTH_COLOR if dry else BORDER_COLOR)
		draw_rect(rect, EMPTY_COLOR)
		var fill := clampf(player.ammo - i, 0.0, 1.0)
		if fill > 0.0:
			var color := AMMO_COLOR if fill >= 1.0 else AMMO_COLOR.darkened(0.45)
			draw_rect(Rect2(rect.position, Vector2(roundf(rect.size.x * fill), rect.size.y)), color)


func _draw_medkits(player: Player) -> void:
	for i in player.max_medkits:
		var rect := Rect2(8 + i * 11, 33, 8, 8)
		draw_rect(rect.grow(1), BORDER_COLOR)
		var owned := i < player.medkits
		draw_rect(rect, KIT_COLOR if owned else EMPTY_COLOR)
		if owned:
			draw_rect(Rect2(rect.position + Vector2(3, 1), Vector2(2, 6)), Color.WHITE)
			draw_rect(Rect2(rect.position + Vector2(1, 3), Vector2(6, 2)), Color.WHITE)


func _draw_centered(text: String, y: float, font_size: int, color: Color) -> void:
	var shadow_pos := Vector2(1, y + 1)
	draw_string(_font, shadow_pos, text, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, BORDER_COLOR)
	draw_string(_font, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, color)

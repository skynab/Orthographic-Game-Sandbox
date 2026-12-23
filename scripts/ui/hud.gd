extends Control
## Health pips, ammo bar, med-kits, wave counter and announcements, drawn directly
## in the 640x360 canvas. Polls the player and wave director each frame.

const HEALTH_COLOR := Color(0.92, 0.32, 0.3)
const AMMO_COLOR := Color(1.0, 0.86, 0.4)
const KIT_COLOR := Color(0.45, 0.9, 0.55)
const EMPTY_COLOR := Color(0.16, 0.14, 0.2)
const BORDER_COLOR := Color(0.05, 0.04, 0.08)
const BANNER_TIME := 2.2

var _font: Font
var _banner_text := ""
var _banner_left := 0.0
var _seen_serial := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_font = ThemeDB.fallback_font


func _process(delta: float) -> void:
	var director := get_tree().get_first_node_in_group("wave_director") as WaveDirector
	if director and director.banner_serial != _seen_serial:
		_seen_serial = director.banner_serial
		_banner_text = director.banner
		_banner_left = BANNER_TIME
	_banner_left -= delta
	queue_redraw()


func _draw() -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player:
		_draw_health(player)
		_draw_ammo(player)
		_draw_medkits(player)
		if player.health.is_dead():
			_draw_centered("YOU DIED", 172.0, 24, HEALTH_COLOR)

	var director := get_tree().get_first_node_in_group("wave_director") as WaveDirector
	if director:
		if director.wave > 0:
			_draw_centered("WAVE %d/%d" % [director.wave, director.waves.size()], 16.0, 10, Color(1, 1, 1, 0.8))
		if _banner_left > 0.0 and _banner_text != "":
			_draw_centered(_banner_text, 120.0, 20, Color(1, 0.95, 0.85))
		if director.is_finished():
			_draw_centered("Press E / B to fight again", 145.0, 10, Color(1, 1, 1, 0.85))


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

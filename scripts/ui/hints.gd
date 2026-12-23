extends Control
## One-time control hints for new players, shown at the bottom of the screen
## when they first matter (moving, the first fight, low health, the first
## drive, the first stop, the pause menu). Each shows once per save, in
## keyboard or gamepad wording, and goes away after a while or once done.

const SHOW_TIME := 8.0

## id -> [keyboard text, gamepad text]
const TEXT := {
	&"move": ["Move with WASD", "Move with the left stick"],
	&"fight": ["Left click: attack   Space: dash   Hold right click: aim, release to fire",
			"X: attack   A: dash   Hold RT: aim, release to fire"],
	&"heal": ["Q: use a med-kit", "Y: use a med-kit"],
	&"drive": ["W / S: throttle and brake   A / D: steer   Space: handbrake",
			"RT / LT: throttle and brake   Left stick: steer   A: handbrake"],
	&"stop": ["Slow down near a stop and press E to get out", "Slow down near a stop and press B to get out"],
	&"pause": ["Esc: pause menu, journal and saving", "Start: pause menu, journal and saving"],
}

var current := &""

var _time_left := 0.0
var _clock := 0.0
var _start_position := Vector3.ZERO
var _font: Font


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	EventBus.level_changed.connect(func(_level: Node) -> void:
		_clock = 0.0
		current = &"")


func show_hint(id: StringName) -> void:
	if GameState.is_flag_set(_flag(id)) or current == id:
		return
	GameState.set_flag(_flag(id))
	current = id
	_time_left = SHOW_TIME
	var player := get_tree().get_first_node_in_group("player") as Node3D
	_start_position = player.global_position if player else Vector3.ZERO


func _process(delta: float) -> void:
	_clock += delta
	if current != &"":
		_time_left -= delta
		if _time_left <= 0.0 or _done(current):
			current = &""
	elif not Dialogue.is_active and not SceneLoader.is_traveling and SceneLoader.current_level:
		_check_triggers()
	queue_redraw()


func _check_triggers() -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	var crawler := get_tree().get_first_node_in_group("crawler") as Crawler
	if player:
		if _clock > 1.5:
			show_hint(&"move")
		if player.health.health <= 2 and player.medkits > 0:
			show_hint(&"heal")
		for node in get_tree().get_nodes_in_group("enemy"):
			var enemy := node as Enemy
			if enemy and enemy.is_awake() and enemy.global_position.distance_to(player.global_position) < 12.0:
				show_hint(&"fight")
				break
		if GameState.is_flag_set(_flag(&"move")) and _clock > 25.0:
			show_hint(&"pause")
	if crawler:
		if _clock > 1.0:
			show_hint(&"drive")
		if GameState.is_flag_set(_flag(&"drive")) and crawler.speed() > 6.0:
			for node in get_tree().get_nodes_in_group("poi"):
				if (node as Node3D).global_position.distance_to(crawler.global_position) < 30.0:
					show_hint(&"stop")
					break


## Some hints go away as soon as the player has done the thing.
func _done(id: StringName) -> bool:
	var player := get_tree().get_first_node_in_group("player") as Player
	match id:
		&"move":
			return player != null and player.global_position.distance_to(_start_position) > 3.0 and _time_left < SHOW_TIME - 2.0
		&"heal":
			return player == null or player.state_machine.current_name() == &"Heal"
		&"pause":
			return get_tree().paused
	return false


func _draw() -> void:
	if current == &"" or Dialogue.is_active:
		return
	var text: String = TEXT[current][1 if InputMode.using_gamepad else 0]
	var alpha := clampf(_time_left / 0.6, 0.0, 1.0) * clampf((SHOW_TIME - _time_left) / 0.3, 0.0, 1.0)
	var text_size := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
	var box := Rect2(Vector2((size.x - text_size.x) / 2.0 - 8.0, 300.0), Vector2(text_size.x + 16.0, 20.0)).abs()
	box.position = box.position.round()
	draw_rect(box, Color(DialogStyle.BG, 0.85 * alpha))
	draw_rect(box, Color(DialogStyle.BORDER, alpha), false, 1.0)
	draw_string(_font, box.position + Vector2(8, 14), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(DialogStyle.HIGHLIGHT, alpha))


func _flag(id: StringName) -> StringName:
	return StringName("hint_" + String(id))

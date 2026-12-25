extends Control
## One-time control hints for new players, shown at the bottom of the screen
## when they first matter (moving, the first fight, low health, the first
## drive, the first stop, the pause menu). Each shows once per save, in
## keyboard or gamepad wording, and goes away after a while or once done.
## The first road chase gets the roof gun's controls.

const SHOW_TIME := 8.0

## id -> text; {action} names are replaced with that action's current binding
## (keyboard or gamepad, whichever the player is using).
const TEXT := {
	&"move": "Move: {move_up} {move_left} {move_down} {move_right}",
	&"fight": "{attack}: attack   {dash}: dash   Hold {shoot}: aim, release to fire",
	&"heal": "{heal}: use a med-kit",
	&"drive": "{accelerate} / {brake}: throttle and brake   {steer_left} / {steer_right}: steer   {handbrake}: handbrake",
	&"stop": "Slow down near a stop and press {interact} to get out",
	&"pause": "{pause}: pause menu, journal, options and saving",
	&"shield": "Shielded: hit it from behind, or break the guard with a combo finisher",
	&"crew": "Your crew wait by the parked Crawler. {interact}: talk to them",
	&"mortar": "Red circles mark incoming shells: get clear, or {dash} through the blast",
	&"gun": "Raiders! Aim the roof gun with the mouse or right stick   Hold {vehicle_fire}: fire",
	&"travel": "{pause}, then Travel: drive straight to any stop you've visited (it costs the fuel)",
	&"camp": "Night: stop anywhere and press {interact} to make camp until dawn",
}
const NAME_RE := "\\{([a-z_]+)\\}"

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
	if crawler and current == &"" and _clock > 4.0 and FastTravel.destinations(get_tree()).size() >= 2:
		show_hint(&"travel")
	if player:
		if _clock > 1.5:
			show_hint(&"move")
		if player.health.health <= 2 and player.medkits > 0:
			show_hint(&"heal")
		var near_enemy := false
		var near_shield := false
		for node in get_tree().get_nodes_in_group("enemy"):
			var enemy := node as Enemy
			if enemy and enemy.is_awake() and enemy.global_position.distance_to(player.global_position) < 12.0:
				near_enemy = true
				near_shield = near_shield or enemy.guard_arc_degrees > 0.0
		if near_enemy:
			show_hint(&"fight")
		if near_shield and current == &"":
			show_hint(&"shield")
		if current == &"":
			for shell in get_tree().get_nodes_in_group("mortar_shell"):
				if (shell as Node3D).global_position.distance_to(player.global_position) < 9.0:
					show_hint(&"mortar")
					break
		if not near_enemy and current == &"":
			for node in get_tree().get_nodes_in_group("crew_camp"):
				for npc: Node3D in (node as CrewCamp).members.values():
					if npc.global_position.distance_to(player.global_position) < 6.0:
						show_hint(&"crew")
		if GameState.is_flag_set(_flag(&"move")) and _clock > 25.0:
			show_hint(&"pause")
	if crawler:
		if crawler.roof_gun and crawler.roof_gun.active:
			show_hint(&"gun")
		if _clock > 1.0:
			show_hint(&"drive")
		if current == &"" and crawler.can_make_camp() and GameState.is_flag_set(_flag(&"drive")):
			show_hint(&"camp")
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
	var text := fill(TEXT[current])
	var alpha := clampf(_time_left / 0.6, 0.0, 1.0) * clampf((SHOW_TIME - _time_left) / 0.3, 0.0, 1.0)
	var text_size := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
	var box := Rect2(Vector2((size.x - text_size.x) / 2.0 - 8.0, 300.0), Vector2(text_size.x + 16.0, 20.0)).abs()
	box.position = box.position.round()
	draw_rect(box, Color(DialogStyle.BG, 0.85 * alpha))
	draw_rect(box, Color(DialogStyle.BORDER, alpha), false, 1.0)
	draw_string(_font, box.position + Vector2(8, 14), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(DialogStyle.HIGHLIGHT, alpha))


## Replace {action} with that action's binding for the current device.
static func fill(template: String) -> String:
	var out := template
	for found in RegEx.create_from_string(NAME_RE).search_all(template):
		out = out.replace(found.get_string(0), Settings.label(StringName(found.get_string(1)), InputMode.using_gamepad))
	return out.replace("Left stick up Left stick left Left stick down Left stick right", "Left stick")


func _flag(id: StringName) -> StringName:
	return StringName("hint_" + String(id))

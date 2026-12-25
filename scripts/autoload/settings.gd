extends Node
## Player settings, saved to user://settings.cfg and applied at startup:
## audio volumes (Master / Music / SFX buses), screen shake, rumble and hitstop,
## reduced flashing, text speed, fullscreen, and control rebinding.
## Control labels for prompts and hints come from here too, so they follow
## whatever the player has bound.
## A test run (a scene under res://tests/) uses user://test_settings.cfg, so the
## tests start from the defaults and never change the player's own settings.

signal changed

const PATH := "user://settings.cfg"
const TEST_PATH := "user://test_settings.cfg"
const TEXT_SPEEDS := [0.5, 1.0, 2.0, 100.0]
const TEXT_SPEED_NAMES := ["Slow", "Normal", "Fast", "Instant"]
const SHAKE_LEVELS := [0.0, 0.5, 1.0]
const SHAKE_NAMES := ["Off", "Low", "Full"]
const RUMBLE_LEVELS := [0.0, 0.5, 1.0]
const RUMBLE_NAMES := ["Off", "Low", "Full"]
## Actions the player can rebind, in menu order, with their menu names.
const REBINDABLE := [
	[&"move_up", "Move up"], [&"move_down", "Move down"], [&"move_left", "Move left"], [&"move_right", "Move right"],
	[&"dash", "Dash"], [&"attack", "Attack"], [&"shoot", "Aim / fire"], [&"heal", "Use med-kit"],
	[&"interact", "Talk / use"], [&"accelerate", "Throttle"], [&"brake", "Brake / reverse"],
	[&"steer_left", "Steer left"], [&"steer_right", "Steer right"], [&"handbrake", "Handbrake"],
	[&"vehicle_fire", "Roof gun"],
	[&"map", "Map"],
]
const JOY_BUTTONS := ["A", "B", "X", "Y", "Back", "Guide", "Start", "L3", "R3", "LB", "RB", "D-pad up", "D-pad down", "D-pad left", "D-pad right"]
const JOY_AXES := [["Left stick left", "Left stick right"], ["Left stick up", "Left stick down"],
	["Right stick left", "Right stick right"], ["Right stick up", "Right stick down"], ["LT", "LT"], ["RT", "RT"]]

var master_volume := 1.0
var music_volume := 0.8
var sfx_volume := 1.0
## Multiplier for screen shake (0 = off).
var screen_shake := 1.0
## Gamepad rumble strength (0 = off). Only felt while playing on a gamepad.
var rumble := 1.0
var hitstop := true
## Softer, shorter white hit flashes.
var reduce_flashing := false
## Index into TEXT_SPEEDS.
var text_speed_index := 1
var fullscreen := false
## Assist: three extra health pips.
var assist_health := false
## Assist: enemies (and bosses, and shells) take half as long again to wind up.
var assist_windups := false
## Attack warnings (telegraph strips, boss rings, the sweep wedge, mortar
## circles) in one bright, opaque yellow instead of reds, oranges and pinks.
var high_contrast := false
## Tread marks and footprints on the ground (the Wrecker trail in Tobin's job
## shows either way: you need it to find the camp).
var ground_marks := true

const HIGH_CONTRAST := Color(1.0, 0.95, 0.15)
static var _warning_material: StandardMaterial3D

const ASSIST_HEALTH := 3
const ASSIST_WINDUP := 1.5

## The InputMap as the project defines it, before any rebinding.
var _default_events: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_buses()
	for entry in REBINDABLE:
		_default_events[entry[0]] = InputMap.action_get_events(entry[0]).duplicate()
	load_settings()


## Multiplier on every enemy wind-up and warning (1, or 1.5 with the assist).
func windup_scale() -> float:
	return ASSIST_WINDUP if assist_windups else 1.0


## A warning's colour: as designed, or the high-contrast yellow.
func warning_color(designed: Color) -> Color:
	return Color(HIGH_CONTRAST, maxf(designed.a, 0.85)) if high_contrast else designed


## For opaque warning meshes: a shared high-contrast material, or null (keep
## the mesh's own) when the option is off.
func warning_material() -> StandardMaterial3D:
	if not high_contrast:
		return null
	if _warning_material == null:
		_warning_material = StandardMaterial3D.new()
		_warning_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_warning_material.albedo_color = HIGH_CONTRAST
	return _warning_material


## The player's health pips, with the assist.
func player_max_health(base: int) -> int:
	return base + (ASSIST_HEALTH if assist_health else 0)


## Multiplier on dialogue typing speed.
func text_speed() -> float:
	return TEXT_SPEEDS[text_speed_index]


func apply() -> void:
	_set_bus_volume(&"Master", master_volume)
	_set_bus_volume(&"Music", music_volume)
	_set_bus_volume(&"SFX", sfx_volume)
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.get_name() != "headless" and DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)
	changed.emit()


func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "master", master_volume)
	config.set_value("audio", "music", music_volume)
	config.set_value("audio", "sfx", sfx_volume)
	config.set_value("gameplay", "screen_shake", screen_shake)
	config.set_value("gameplay", "rumble", rumble)
	config.set_value("gameplay", "hitstop", hitstop)
	config.set_value("gameplay", "reduce_flashing", reduce_flashing)
	config.set_value("gameplay", "assist_health", assist_health)
	config.set_value("gameplay", "assist_windups", assist_windups)
	config.set_value("gameplay", "high_contrast", high_contrast)
	config.set_value("gameplay", "ground_marks", ground_marks)
	config.set_value("gameplay", "text_speed", text_speed_index)
	config.set_value("display", "fullscreen", fullscreen)
	for entry in REBINDABLE:
		var action: StringName = entry[0]
		var events := InputMap.action_get_events(action)
		if events != _default_events[action]:
			config.set_value("controls", String(action), events.map(_event_to_dict))
	config.save(_path())


func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(_path()) == OK:
		master_volume = config.get_value("audio", "master", master_volume)
		music_volume = config.get_value("audio", "music", music_volume)
		sfx_volume = config.get_value("audio", "sfx", sfx_volume)
		screen_shake = config.get_value("gameplay", "screen_shake", screen_shake)
		rumble = config.get_value("gameplay", "rumble", rumble)
		hitstop = config.get_value("gameplay", "hitstop", hitstop)
		reduce_flashing = config.get_value("gameplay", "reduce_flashing", reduce_flashing)
		assist_health = config.get_value("gameplay", "assist_health", assist_health)
		assist_windups = config.get_value("gameplay", "assist_windups", assist_windups)
		high_contrast = config.get_value("gameplay", "high_contrast", high_contrast)
		ground_marks = config.get_value("gameplay", "ground_marks", ground_marks)
		text_speed_index = clampi(config.get_value("gameplay", "text_speed", text_speed_index), 0, TEXT_SPEEDS.size() - 1)
		fullscreen = config.get_value("display", "fullscreen", fullscreen)
		for entry in REBINDABLE:
			if not config.has_section_key("controls", String(entry[0])):
				continue
			var saved: Variant = config.get_value("controls", String(entry[0]))
			if saved is Array:
				_set_events(entry[0], saved.map(_dict_to_event).filter(func(e: Variant) -> bool: return e != null))
	apply()


func reset_all() -> void:
	master_volume = 1.0
	music_volume = 0.8
	sfx_volume = 1.0
	screen_shake = 1.0
	rumble = 1.0
	hitstop = true
	reduce_flashing = false
	assist_health = false
	assist_windups = false
	high_contrast = false
	ground_marks = true
	text_speed_index = 1
	fullscreen = false
	reset_controls()
	apply()


func reset_controls() -> void:
	for action in _default_events:
		_set_events(action, _default_events[action])


# --- Rebinding ----------------------------------------------------------------------

## True for gamepad events, false for keyboard / mouse.
static func is_gamepad_event(event: InputEvent) -> bool:
	return event is InputEventJoypadButton or event is InputEventJoypadMotion


## Make `event` the action's binding for its device type (keyboard+mouse or
## gamepad), replacing the old one of that type. The other device's stays.
func rebind(action: StringName, event: InputEvent) -> void:
	var pad := is_gamepad_event(event)
	var kept: Array = InputMap.action_get_events(action).filter(func(e: InputEvent) -> bool: return is_gamepad_event(e) != pad)
	# Keep the arrow keys / D-pad alternatives out of it: one binding per device.
	kept.push_front(_clean(event))
	_set_events(action, kept)


## Name of the action's first binding for the given device, e.g. "E", "B", "Left mouse".
func label(action: StringName, gamepad: bool) -> String:
	for event in InputMap.action_get_events(action):
		if is_gamepad_event(event) == gamepad:
			return event_name(event)
	return "?"


static func event_name(event: InputEvent) -> String:
	if event is InputEventKey:
		var code: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		# Name the key as it's labelled on this keyboard layout (not possible headless).
		var local := code
		if event.physical_keycode != KEY_NONE and DisplayServer.get_name() != "headless":
			local = DisplayServer.keyboard_get_keycode_from_physical(code)
		return OS.get_keycode_string(local)
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				return "Left mouse"
			MOUSE_BUTTON_RIGHT:
				return "Right mouse"
			MOUSE_BUTTON_MIDDLE:
				return "Middle mouse"
		return "Mouse %d" % event.button_index
	if event is InputEventJoypadButton:
		return JOY_BUTTONS[event.button_index] if event.button_index < JOY_BUTTONS.size() else "Button %d" % event.button_index
	if event is InputEventJoypadMotion:
		if event.axis < JOY_AXES.size():
			return JOY_AXES[event.axis][0 if event.axis_value < 0.0 else 1]
		return "Axis %d" % event.axis
	return "?"


func _set_events(action: StringName, events: Array) -> void:
	InputMap.action_erase_events(action)
	for event: InputEvent in events:
		InputMap.action_add_event(action, event)


## A minimal copy of a captured event (device-independent, no pressed state).
func _clean(event: InputEvent) -> InputEvent:
	return _dict_to_event(_event_to_dict(event))


func _event_to_dict(event: InputEvent) -> Dictionary:
	if event is InputEventKey:
		return {"type": "key", "code": int(event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode)}
	if event is InputEventMouseButton:
		return {"type": "mouse", "button": int(event.button_index)}
	if event is InputEventJoypadButton:
		return {"type": "joy_button", "button": int(event.button_index)}
	if event is InputEventJoypadMotion:
		return {"type": "joy_axis", "axis": int(event.axis), "value": 1.0 if event.axis_value > 0.0 else -1.0}
	return {}


func _dict_to_event(data: Dictionary) -> InputEvent:
	match data.get("type", ""):
		"key":
			var key := InputEventKey.new()
			key.physical_keycode = int(data.code)
			return key
		"mouse":
			var mouse := InputEventMouseButton.new()
			mouse.button_index = int(data.button)
			return mouse
		"joy_button":
			var button := InputEventJoypadButton.new()
			button.button_index = int(data.button)
			return button
		"joy_axis":
			var motion := InputEventJoypadMotion.new()
			motion.axis = int(data.axis)
			motion.axis_value = float(data.value)
			return motion
	return null


func _ensure_buses() -> void:
	for bus_name in [&"Music", &"SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var index := AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, bus_name)
			AudioServer.set_bus_send(index, &"Master")


func _set_bus_volume(bus_name: StringName, volume: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index >= 0:
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volume, 0.0001)))
		AudioServer.set_bus_mute(index, volume <= 0.001)


## Where settings live: PATH, or TEST_PATH in a test run.
func _path() -> String:
	for arg in OS.get_cmdline_args():
		if arg.begins_with("res://tests/"):
			return TEST_PATH
	return PATH

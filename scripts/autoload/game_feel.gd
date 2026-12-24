extends Node
## Hit feedback: hitstop (a brief global slow-down), screen shake and gamepad
## rumble. Every shake also rumbles the pad (scaled by Settings.rumble, not by
## the screen-shake setting), so hits, crashes, slams and rams are felt.

var _hitstop_token := 0
## The last rumble started, as [strength, seconds] (for tests and the debug readout).
var last_rumble: Array = [0.0, 0.0]


## Slow the whole game to `time_scale` for `duration` real seconds.
func hitstop(duration: float, time_scale: float = 0.05) -> void:
	if duration <= 0.0 or not Settings.hitstop:
		return
	_hitstop_token += 1
	var token := _hitstop_token
	Engine.time_scale = time_scale
	# Unscaled timer, so it still runs out while the game is slowed.
	await get_tree().create_timer(duration, true, false, true).timeout
	if token == _hitstop_token:
		Engine.time_scale = 1.0


## Kick the camera by up to `pixels` low-res pixels; it settles on its own.
func shake(pixels: float) -> void:
	var cam := get_tree().get_first_node_in_group("pixel_camera") as PixelCamera
	if cam and Settings.screen_shake > 0.0:
		cam.add_shake(pixels * Settings.screen_shake)
	rumble(clampf(pixels / 8.0, 0.1, 1.0), 0.08 + clampf(pixels, 0.0, 8.0) * 0.025)


## Rumble every connected pad: `strength` 0..1 for `seconds`. Nothing happens
## on mouse and keyboard, or with rumble off in the options.
func rumble(strength: float, seconds: float) -> void:
	if Settings.rumble <= 0.0 or not InputMode.using_gamepad:
		return
	var amount := clampf(strength * Settings.rumble, 0.0, 1.0)
	last_rumble = [amount, seconds]
	for device in Input.get_connected_joypads():
		# Weak motor for texture, strong motor for weight.
		Input.start_joy_vibration(device, minf(amount * 1.2, 1.0), amount * amount, seconds)


func stop_rumble() -> void:
	for device in Input.get_connected_joypads():
		Input.stop_joy_vibration(device)


func reset() -> void:
	_hitstop_token += 1
	Engine.time_scale = 1.0
	stop_rumble()


## Set the toon shader's per-instance `tint` on every mesh under `root`.
static func set_tint(root: Node, color: Color) -> void:
	if root is GeometryInstance3D:
		root.set_instance_shader_parameter(&"tint", color)
	for child in root.get_children():
		set_tint(child, color)


## Hard flash (no fade, which reads better at low resolution).
func flash(root: Node, color: Color, duration: float) -> void:
	if Settings.reduce_flashing:
		color.a *= 0.35
	set_tint(root, color)
	var tween := root.create_tween()
	tween.tween_interval(duration)
	tween.tween_callback(set_tint.bind(root, Color(0, 0, 0, 0)))

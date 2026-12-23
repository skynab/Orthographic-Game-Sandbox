extends Node
## Tracks whether the player is on mouse + keyboard or a gamepad, and where the
## mouse is in root-viewport coordinates (the 640x360 canvas). Used for aiming
## now, and for showing the right button prompts later.

signal mode_changed(using_gamepad: bool)

const STICK_DEADZONE := 0.3
## Ignore tiny mouse jitter so a resting hand doesn't steal focus from the pad.
const MOUSE_MOTION_THRESHOLD := 1.0

var using_gamepad := false
var mouse_position := Vector2.ZERO


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		mouse_position = event.position
		if event.relative.length() >= MOUSE_MOTION_THRESHOLD:
			_set_gamepad(false)
	elif event is InputEventMouseButton:
		mouse_position = event.position
		_set_gamepad(false)
	elif event is InputEventKey:
		_set_gamepad(false)
	elif event is InputEventJoypadButton:
		_set_gamepad(true)
	elif event is InputEventJoypadMotion and absf(event.axis_value) > STICK_DEADZONE:
		_set_gamepad(true)


func _set_gamepad(value: bool) -> void:
	if using_gamepad == value:
		return
	using_gamepad = value
	mode_changed.emit(value)

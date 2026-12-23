class_name InputBuffer
extends Node
## Remembers recent presses so an input pressed slightly too early still counts.
## The owner calls poll(delta) at the start of each physics tick; states then
## call consume(action) when they're able to act on it.

@export var actions: Array[StringName] = [&"dash", &"attack", &"shoot", &"heal", &"interact"]
## How long a press stays valid, in seconds.
@export var buffer_time := 0.1

## Seconds since this buffer started polling. Also a handy gameplay clock.
var time := 0.0

var _pressed_at: Dictionary = {}


func poll(delta: float) -> void:
	time += delta
	for action in actions:
		if Input.is_action_just_pressed(action):
			_pressed_at[action] = time


## True (and forgets the press) if `action` was pressed within `window`
## seconds. A negative window means buffer_time. A window of 0 means
## "pressed this tick".
func consume(action: StringName, window: float = -1.0) -> bool:
	if window < 0.0:
		window = buffer_time
	var pressed_at: float = _pressed_at.get(action, -INF)
	if time - pressed_at <= window:
		_pressed_at.erase(action)
		return true
	return false


func clear(action: StringName) -> void:
	_pressed_at.erase(action)


func clear_all() -> void:
	_pressed_at.clear()

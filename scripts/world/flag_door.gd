class_name FlagDoor
extends AnimatableBody3D
## A door (or gate, or barrier) whose state follows story flags:
## open while every flag in `open_when` is set, except while `closed_while` is
## set, unless `reopen_when` is also set. It sinks into the floor to open and
## rises to close (so a boss arena can shut behind you and open again after).

@export var open_when: PackedStringArray = []
@export var closed_while := &""
@export var reopen_when := &""
@export var travel := 3.2
@export var move_time := 0.9

var is_open := false

var _closed_y := 0.0
var _tween: Tween


func _ready() -> void:
	_closed_y = position.y
	is_open = _should_be_open()
	position.y = _closed_y - (travel if is_open else 0.0)
	EventBus.flag_changed.connect(func(_flag: StringName, _value: Variant) -> void: _refresh())


func _should_be_open() -> bool:
	for flag in open_when:
		if not GameState.is_flag_set(StringName(flag)):
			return false
	if closed_while != &"" and GameState.is_flag_set(closed_while):
		return reopen_when != &"" and GameState.is_flag_set(reopen_when)
	return true


func _refresh() -> void:
	var want := _should_be_open()
	if want == is_open:
		return
	is_open = want
	AudioManager.play_sfx_at(&"door", global_position, -2.0, 1.0 if want else 0.85, 0.0)
	if _tween:
		_tween.kill()
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.tween_property(self, "position:y", _closed_y - (travel if want else 0.0), move_time) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	GameFeel.shake(1.5)

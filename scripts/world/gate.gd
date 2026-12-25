extends AnimatableBody3D
## A gate that sinks into the ground once `open_flag` is set in GameState
## (e.g. by a `do set_flag("gate_open")` line in a conversation). Already-open
## gates start open when the level loads.

@export var open_flag := &"gate_open"
@export var open_depth := 3.2
@export var open_time := 1.4

var is_open := false

var _closed_y := 0.0


func _ready() -> void:
	_closed_y = position.y
	EventBus.flag_changed.connect(_on_flag_changed)
	if GameState.is_flag_set(open_flag):
		is_open = true
		position.y = _closed_y - open_depth


func open() -> void:
	if is_open:
		return
	is_open = true
	AudioManager.play_sfx(&"rumble", -2.0, 1.0, 0.0)  # a story beat: heard in full wherever it is
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(self, "position:y", _closed_y - open_depth, open_time) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	# A grinding rumble while it moves.
	for i in 6:
		tween.parallel().tween_callback(GameFeel.shake.bind(1.5)).set_delay(i * open_time / 6.0)


func _on_flag_changed(flag: StringName, _value: Variant) -> void:
	if flag == open_flag and GameState.is_flag_set(open_flag):
		open()

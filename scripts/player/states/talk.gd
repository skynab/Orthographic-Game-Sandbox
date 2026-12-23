extends PlayerState
## In a conversation: stand still, face whoever you're talking to, and let the
## camera frame both of you. Leaves on the first tick after the conversation
## ends and drops anything buffered meanwhile, so the press that closed the
## dialog doesn't also swing, dash or start the conversation again.

var _ended := false


func _ready() -> void:
	Dialogue.conversation_ended.connect(func() -> void: _ended = true)


func enter(_msg: Dictionary) -> void:
	_ended = false
	player.aim_line.visible = false


func physics_update(delta: float) -> void:
	player.apply_movement(Vector3.ZERO, 0.0, delta)
	var partner := Dialogue.partner
	if is_instance_valid(partner):
		var to_partner := partner.global_position - player.global_position
		to_partner.y = 0.0
		player.face(to_partner, delta)
		player.camera_look_ahead = to_partner * 0.5
	if _ended or not Dialogue.is_active:
		player.input_buffer.clear_all()
		player.camera_look_ahead = Vector3.ZERO
		machine.transition_to(&"Move")

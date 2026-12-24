extends PlayerState
## Standing and running. The hub state: every action starts from here.


## Seconds between footsteps at full speed.
const STEP_TIME := 0.3

var _step_timer := 0.0


func physics_update(delta: float) -> void:
	var direction := player.get_move_input()
	player.apply_movement(direction, player.move_speed, delta)
	player.face(direction, delta)
	var flat := Vector3(player.velocity.x, 0.0, player.velocity.z)
	if flat.length() > 1.5:
		_step_timer -= delta * flat.length() / player.move_speed
		if _step_timer <= 0.0:
			_step_timer = STEP_TIME
			AudioManager.play_sfx(&"step", -14.0, 1.0, 0.12)
	else:
		_step_timer = 0.0
	player.camera_look_ahead = flat / player.move_speed * player.look_ahead_move

	if player.focused_interactable and player.input_buffer.consume(&"interact"):
		player.focused_interactable.interact(player)
		return
	if player.try_dash():
		return
	if player.input_buffer.consume(&"attack"):
		machine.transition_to(&"Melee")
	elif Input.is_action_pressed("shoot") or player.input_buffer.consume(&"shoot"):
		machine.transition_to(&"Aim")
	elif player.can_heal() and player.input_buffer.consume(&"heal"):
		machine.transition_to(&"Heal")

extends PlayerState
## Standing and running. The hub state: every action starts from here.


func physics_update(delta: float) -> void:
	var direction := player.get_move_input()
	player.apply_movement(direction, player.move_speed, delta)
	player.face(direction, delta)
	var flat := Vector3(player.velocity.x, 0.0, player.velocity.z)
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

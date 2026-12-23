extends PlayerState
## Standing and running.


func physics_update(delta: float) -> void:
	var direction := player.get_move_input()
	player.apply_movement(direction, player.move_speed, delta)
	player.face(direction, delta)
	var flat := Vector3(player.velocity.x, 0.0, player.velocity.z)
	player.camera_look_ahead = flat / player.move_speed * player.look_ahead_move

	if player.try_dash():
		return
	if Input.is_action_pressed("shoot"):
		machine.transition_to(&"Aim")

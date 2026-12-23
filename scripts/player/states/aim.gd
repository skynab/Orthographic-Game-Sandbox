extends PlayerState
## Hold shoot to aim (slower movement, aim line, camera leans toward the target);
## release to fire. Dashing cancels the shot.

@export var move_speed_scale := 0.45


func enter(_msg: Dictionary) -> void:
	player.aim_line.visible = true
	player.model.aiming = true
	_point_line()


func exit() -> void:
	player.aim_line.visible = false
	player.model.aiming = false


func physics_update(delta: float) -> void:
	var direction := player.get_move_input()
	player.apply_movement(direction, player.move_speed * move_speed_scale, delta)
	_point_line()
	player.face(player.aim_direction, delta)
	player.camera_look_ahead = player.aim_direction * player.look_ahead_aim

	if player.try_dash():
		return
	if not Input.is_action_pressed("shoot"):
		player.try_fire(player.aim_direction)
		machine.transition_to(&"Move")


func _point_line() -> void:
	var aim := player.update_aim_direction()
	player.aim_line.rotation.y = Player.yaw_of(aim)

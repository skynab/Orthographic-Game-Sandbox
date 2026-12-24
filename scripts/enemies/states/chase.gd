extends EnemyState
## Close in on the target along the navmesh (or back off if it's too close),
## and start an attack when it's in range and in sight.


func physics_update(delta: float) -> void:
	if not enemy.has_target():
		enemy.brake(delta)
		return
	var distance := enemy.distance_to_target()
	if enemy.retreat_range > 0.0 and distance < enemy.retreat_range:
		enemy.steer(-enemy.direction_to_target(), enemy.move_speed, delta)
		enemy.face(enemy.direction_to_target(), delta)
		return
	if distance <= enemy.attack_range and (not enemy.needs_line_of_sight or enemy.has_line_of_sight()):
		machine.transition_to(&"Telegraph")
		return
	enemy.navigate_toward(enemy.target.global_position, enemy.move_speed, delta)

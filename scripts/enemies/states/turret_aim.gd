extends EnemyState
## The turret's "chase": it can't move, so it turns toward the target (slowly,
## at the enemy's turn_speed) and winds up once it's lined up, in range and in
## sight. Circling it at close range keeps you out of its sights.

## How close to lined up it has to be before winding up.
@export var lock_degrees := 14.0
## Traverse speed: steady, so its sweep is easy to read.
@export var turn_degrees := 80.0


func physics_update(delta: float) -> void:
	enemy.brake(delta)
	if not enemy.has_target():
		return
	var to_target := enemy.direction_to_target()
	var angle := enemy.facing.signed_angle_to(to_target, Vector3.UP)
	var step := deg_to_rad(turn_degrees) * delta
	enemy.face(enemy.facing.rotated(Vector3.UP, clampf(angle, -step, step)), 0.0, true)
	var lined_up := rad_to_deg(enemy.facing.angle_to(to_target)) <= lock_degrees
	if lined_up and enemy.distance_to_target() <= enemy.attack_range and enemy.has_line_of_sight():
		machine.transition_to(&"Telegraph")

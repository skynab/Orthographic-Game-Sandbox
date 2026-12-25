extends EnemyState
## Placed enemies wait here (Enemy.start_idle) until they see the player
## within `notice_range`, then hunt. Getting hit wakes them too (Stagger -> Chase).

@export var notice_range := 11.0


func physics_update(delta: float) -> void:
	enemy.brake(delta)
	if not enemy.has_target() or enemy.passive:
		return
	if enemy.distance_to_target() <= notice_range and enemy.has_line_of_sight():
		AudioManager.play_sfx_at(&"telegraph", enemy.global_position, -10.0, 0.8)
		machine.transition_to(&"Chase")

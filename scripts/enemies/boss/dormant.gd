extends BossState
## Asleep in the sump until the level wakes it (Enemy.wake via the trigger).


func enter(_msg: Dictionary) -> void:
	enemy.super_armor = true
	enemy.is_invulnerable = true
	ring.visible = false


func physics_update(delta: float) -> void:
	enemy.brake(delta)

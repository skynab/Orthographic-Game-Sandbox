extends BossState
## Wakes with a roar, then starts fighting.

@export var duration := 1.4

var _t := 0.0


func enter(_msg: Dictionary) -> void:
	_t = 0.0
	enemy.is_invulnerable = false
	AudioManager.play_sfx_at(&"roar", enemy.global_position, 2.0, 1.0, 0.0)
	GameFeel.shake(6.0)
	model.glow = 1.0


func physics_update(delta: float) -> void:
	_t += delta
	enemy.brake(delta)
	if enemy.has_target():
		enemy.face(enemy.direction_to_target(), delta)
	if _t >= duration:
		model.glow = 0.3
		machine.transition_to(&"Decide")

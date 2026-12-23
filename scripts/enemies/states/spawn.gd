extends EnemyState
## Rise out of the floor, flickering and invulnerable, then hunt.

@export var duration := 0.6
@export var depth := 1.4

var _t := 0.0


func enter(_msg: Dictionary) -> void:
	_t = 0.0
	enemy.is_invulnerable = true
	enemy.visual.position.y = -depth


func exit() -> void:
	enemy.is_invulnerable = false
	enemy.visual.position.y = 0.0
	GameFeel.set_tint(enemy.visual, Color(0, 0, 0, 0))


func physics_update(delta: float) -> void:
	_t += delta
	var k := clampf(_t / duration, 0.0, 1.0)
	enemy.visual.position.y = -depth * (1.0 - k) * (1.0 - k)
	var on := fmod(_t, 0.1) < 0.05
	GameFeel.set_tint(enemy.visual, Color(1, 1, 1, 0.6 if on else 0.0))
	enemy.brake(delta)
	if enemy.has_target():
		enemy.face(enemy.direction_to_target(), delta)
	if _t >= duration:
		machine.transition_to(&"Chase")

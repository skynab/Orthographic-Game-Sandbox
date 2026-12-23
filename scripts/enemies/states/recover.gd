extends EnemyState
## The punish window after an attack: the enemy stands still, dimmed.

@export var duration := 0.6

var _t := 0.0


func enter(_msg: Dictionary) -> void:
	_t = 0.0
	GameFeel.set_tint(enemy.visual, Color(0.1, 0.1, 0.2, 0.35))


func exit() -> void:
	GameFeel.set_tint(enemy.visual, Color(0, 0, 0, 0))


func physics_update(delta: float) -> void:
	_t += delta
	enemy.brake(delta, 25.0)
	if _t >= duration:
		machine.transition_to(&"Chase")

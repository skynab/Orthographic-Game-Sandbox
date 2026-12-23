extends BossState
## Catching its breath after an attack (dimmed). Stunned after a wall hit.

var _t := 0.0
var _duration := 1.0


func enter(msg: Dictionary) -> void:
	_t = 0.0
	_duration = msg.get("duration", 1.0)
	var stunned: bool = msg.get("stunned", false)
	GameFeel.set_tint(enemy.visual, Color(0.1, 0.1, 0.2, 0.45 if stunned else 0.3))
	model.glow = 0.0 if stunned else 0.2


func exit() -> void:
	GameFeel.set_tint(enemy.visual, Color(0, 0, 0, 0))
	model.glow = 0.3


func physics_update(delta: float) -> void:
	_t += delta
	enemy.brake(delta, 20.0)
	if _t >= _duration:
		machine.transition_to(&"Decide")

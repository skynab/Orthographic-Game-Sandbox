extends EnemyState
## Knocked back by a hit; interrupts whatever the enemy was doing.

@export var duration := 0.3
@export var knockback_friction := 25.0

var _t := 0.0


func enter(msg: Dictionary) -> void:
	_t = 0.0
	var info: DamageInfo = msg.get("info")
	if info:
		var push := info.knockback * enemy.knockback_scale
		enemy.velocity.x = push.x
		enemy.velocity.z = push.z


func physics_update(delta: float) -> void:
	_t += delta
	enemy.brake(delta, knockback_friction)
	if _t >= duration:
		machine.transition_to(&"Chase")

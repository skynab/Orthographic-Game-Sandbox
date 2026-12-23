extends PlayerState
## Knocked back after a hit. No control until it ends; mercy invulnerability
## (HealthComponent.hit_invulnerability) keeps running afterwards.

@export var duration := 0.25
@export var knockback_friction := 30.0

var _t := 0.0


func enter(msg: Dictionary) -> void:
	_t = 0.0
	var info: DamageInfo = msg.get("info")
	if info:
		player.velocity.x = info.knockback.x
		player.velocity.z = info.knockback.z
	player.aim_line.visible = false


func physics_update(delta: float) -> void:
	_t += delta
	var horizontal := Vector3(player.velocity.x, 0.0, player.velocity.z)
	horizontal = horizontal.move_toward(Vector3.ZERO, knockback_friction * delta)
	player.velocity.x = horizontal.x
	player.velocity.z = horizontal.z
	if _t >= duration:
		machine.transition_to(&"Move")

extends BossState
## Lowers itself, marks a lane, and charges down it. Slamming into a wall
## stuns it for a while.

@export var windup := 0.8
@export var speed := 16.0
@export var max_time := 1.4
@export var damage := 2
@export var knockback := 12.0
@export var stun_time := 1.8

var _t := 0.0
var _charging := false
var _direction := Vector3.FORWARD


func enter(_msg: Dictionary) -> void:
	_t = 0.0
	_charging = false
	_direction = enemy.direction_to_target() if enemy.has_target() else enemy.facing
	enemy.face(_direction, 0.0, true)
	enemy.show_telegraph(_direction, 14.0, 2.4)
	AudioManager.play_sfx_at(&"telegraph", enemy.global_position, -2.0, 0.7)


func exit() -> void:
	enemy.hide_telegraph()
	GameFeel.set_tint(enemy.visual, Color(0, 0, 0, 0))


func physics_update(delta: float) -> void:
	_t += delta
	if not _charging:
		enemy.brake(delta)
		GameFeel.set_tint(enemy.visual, Color(1.0, 0.35, 0.2, 0.3 + 0.3 * absf(sin(_t * 18.0))))
		if _t >= scaled(windup):
			_charging = true
			_t = 0.0
			enemy.hide_telegraph()
			GameFeel.set_tint(enemy.visual, Color(0, 0, 0, 0))
			AudioManager.play_sfx_at(&"lunge", enemy.global_position, 2.0, 0.6)
			charge_hitbox.begin()
		return
	enemy.velocity.x = _direction.x * speed
	enemy.velocity.z = _direction.z * speed
	charge_hitbox.strike(DamageInfo.create(damage, _direction * knockback, enemy))
	if _t > 0.15 and enemy.is_on_wall():
		AudioManager.play_sfx_at(&"crash", enemy.global_position, 2.0, 0.8)
		GameFeel.shake(7.0)
		machine.transition_to(&"Recover", {"duration": stun_time, "stunned": true})
	elif _t >= max_time:
		machine.transition_to(&"Recover", {"duration": 0.6})

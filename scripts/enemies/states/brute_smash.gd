extends EnemyState
## Brute attack: a short step forward and a hammer smash in front. Heavy, but
## the long recovery that follows drops its guard.

@export var step_speed := 6.0
@export var step_time := 0.15
@export var strike_time := 0.12
@export var damage := 2
@export var knockback := 12.0

@onready var hitbox: Hitbox = owner.get_node("Visual/Hitbox")

var _t := 0.0
var _direction := Vector3.FORWARD
var _struck := false


func enter(msg: Dictionary) -> void:
	_t = 0.0
	_struck = false
	_direction = msg.get("direction", enemy.facing)
	enemy.face(_direction, 0.0, true)
	enemy.super_armor = true
	hitbox.begin()


func exit() -> void:
	enemy.super_armor = false


func physics_update(delta: float) -> void:
	_t += delta
	if _t < step_time:
		enemy.velocity.x = _direction.x * step_speed
		enemy.velocity.z = _direction.z * step_speed
	else:
		enemy.brake(delta, 30.0)
	if not _struck and _t >= step_time:
		_struck = true
		AudioManager.play_sfx_at(&"slam", enemy.global_position, -2.0, 1.3)
		GameFeel.shake(4.0)
	if _struck and _t < step_time + strike_time:
		hitbox.strike(DamageInfo.create(damage, _direction * knockback, enemy))
	if _t >= step_time + strike_time + 0.1:
		machine.transition_to(&"Recover")

extends EnemyState
## Rusher attack: a straight lunge along the telegraphed line. It can't be
## staggered mid-lunge (super armor), so the answer is to dash through it or
## step aside, then punish the recovery.

@export var speed := 14.0
@export var duration := 0.25
@export var damage := 1
@export var knockback := 9.0

@onready var hitbox: Hitbox = owner.get_node("Hitbox")

var _t := 0.0
var _direction := Vector3.FORWARD


func enter(msg: Dictionary) -> void:
	_t = 0.0
	_direction = msg.get("direction", enemy.facing)
	enemy.face(_direction, 0.0, true)
	enemy.super_armor = true
	hitbox.begin()
	AudioManager.play_sfx_at(&"lunge", enemy.global_position, -2.0)


func exit() -> void:
	enemy.super_armor = false


func physics_update(delta: float) -> void:
	_t += delta
	enemy.velocity.x = _direction.x * speed
	enemy.velocity.z = _direction.z * speed
	hitbox.strike(DamageInfo.create(damage, _direction * knockback, enemy))
	if _t >= duration or (_t > 0.05 and enemy.is_on_wall()):
		machine.transition_to(&"Recover")

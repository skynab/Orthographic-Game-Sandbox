extends EnemyState
## The turret's attack: a burst of shots. The gun keeps turning toward the
## target during the burst, but slowly (`sweep_degrees` a second), so dashing
## or running sideways outpaces it.

@export var projectile_scene: PackedScene
@export var shots := 5
@export var interval := 0.14
@export var sweep_degrees := 45.0
@export var projectile_speed := 11.0
@export var damage := 1
@export var knockback := 5.0

@onready var muzzle: Node3D = owner.get_node("Visual/Muzzle")

var _t := 0.0
var _fired := 0
var _direction := Vector3.FORWARD


func enter(msg: Dictionary) -> void:
	_t = 0.0
	_fired = 0
	_direction = msg.get("direction", enemy.facing)
	enemy.face(_direction, 0.0, true)
	enemy.set_windup(1.0)


func exit() -> void:
	enemy.set_windup(0.0)


func physics_update(delta: float) -> void:
	_t += delta
	enemy.brake(delta)
	if enemy.has_target():
		var to_target := enemy.direction_to_target()
		var angle := _direction.signed_angle_to(to_target, Vector3.UP)
		var step := deg_to_rad(sweep_degrees) * delta
		_direction = _direction.rotated(Vector3.UP, clampf(angle, -step, step))
		enemy.face(_direction, 0.0, true)
	while _fired < shots and _t >= _fired * interval:
		_fire()
	if _fired >= shots and _t >= shots * interval + 0.1:
		machine.transition_to(&"Recover")


func _fire() -> void:
	_fired += 1
	var shot := projectile_scene.instantiate() as Projectile
	enemy.get_parent().add_child(shot)
	var info := DamageInfo.create(damage, _direction * knockback, enemy)
	shot.launch(muzzle.global_position, _direction * projectile_speed, info, Layers.WORLD | Layers.PLAYER_HURTBOX)
	var model := enemy.visual.get_node_or_null("Model")
	if model is TurretModel:
		model.recoil()
	AudioManager.play_sfx_at(&"enemy_shot", enemy.global_position, -6.0, 1.25)

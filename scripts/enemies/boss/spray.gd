extends BossState
## Aims (a sight line toward the player), then fires two staggered fans of
## slow shots. Dash through the gaps or get behind cover.

@export var projectile_scene: PackedScene
@export var windup := 0.7
@export var shots := 7
@export var spread_degrees := 90.0
@export var projectile_speed := 8.0
@export var recover_time := 0.8

var _t := 0.0
var _volley := 0
var _direction := Vector3.FORWARD


func enter(_msg: Dictionary) -> void:
	_t = 0.0
	_volley = 0
	_direction = enemy.direction_to_target() if enemy.has_target() else enemy.facing
	enemy.show_telegraph(_direction, 9.0, 0.12)
	AudioManager.play_sfx_at(&"telegraph", enemy.global_position, -4.0, 0.8)


func exit() -> void:
	enemy.hide_telegraph()
	model.glow = 0.3


func physics_update(delta: float) -> void:
	_t += delta
	enemy.brake(delta)
	if _t < scaled(windup):
		if enemy.has_target():
			_direction = enemy.direction_to_target()
			enemy.face(_direction, delta)
			enemy.show_telegraph(_direction, 9.0, 0.12)
		model.glow = _t / scaled(windup)
		return
	enemy.hide_telegraph()
	var volleys := 2 if phase() < 3 else 3
	if _volley < volleys and _t >= scaled(windup) + _volley * 0.35:
		_fire(0.5 * (_volley % 2))
		_volley += 1
	if _volley >= volleys and _t >= scaled(windup) + volleys * 0.35:
		machine.transition_to(&"Recover", {"duration": recover_time})


func _fire(offset: float) -> void:
	AudioManager.play_sfx_at(&"enemy_shot", enemy.global_position, 0.0, 0.7)
	var origin := enemy.global_position + Vector3.UP * 1.4 + _direction * 1.4
	for i in shots:
		var k := (float(i) + offset) / float(shots - 1) if shots > 1 else 0.5
		var angle := deg_to_rad(lerpf(-spread_degrees / 2.0, spread_degrees / 2.0, clampf(k, 0.0, 1.0)))
		var heading := _direction.rotated(Vector3.UP, angle)
		var shot := projectile_scene.instantiate() as Projectile
		enemy.get_parent().add_child(shot)
		shot.launch(origin, heading * projectile_speed, DamageInfo.create(1, heading * 6.0, enemy), Layers.WORLD | Layers.PLAYER_HURTBOX)

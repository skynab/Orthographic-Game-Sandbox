extends EnemyState
## Gunner attack: fire slow, dodgeable shots down the telegraphed line.

@export var projectile_scene: PackedScene
@export var shots := 1
## Total fan angle when shots > 1.
@export var spread_degrees := 0.0
@export var projectile_speed := 9.0
@export var damage := 1
@export var knockback := 6.0
## Stand still this long after firing before recovering.
@export var follow_through := 0.15

@onready var muzzle: Node3D = owner.get_node("Visual/Muzzle")

var _t := 0.0


func enter(msg: Dictionary) -> void:
	_t = 0.0
	var direction: Vector3 = msg.get("direction", enemy.facing)
	enemy.face(direction, 0.0, true)
	for i in shots:
		var angle := 0.0
		if shots > 1:
			angle = deg_to_rad(lerpf(-spread_degrees / 2.0, spread_degrees / 2.0, float(i) / (shots - 1)))
		var shot_direction := direction.rotated(Vector3.UP, angle)
		var shot := projectile_scene.instantiate() as Projectile
		enemy.get_parent().add_child(shot)
		var info := DamageInfo.create(damage, shot_direction * knockback, enemy)
		shot.launch(muzzle.global_position, shot_direction * projectile_speed, info,
				Layers.WORLD | Layers.PLAYER_HURTBOX)
	enemy.visual.scale = Vector3(1.1, 0.9, 1.1)
	AudioManager.play_sfx_at(&"enemy_shot", enemy.global_position, -3.0)


func physics_update(delta: float) -> void:
	_t += delta
	enemy.brake(delta)
	enemy.visual.scale = enemy.visual.scale.lerp(Vector3.ONE, 1.0 - exp(-14.0 * delta))
	if _t >= follow_through:
		enemy.visual.scale = Vector3.ONE
		machine.transition_to(&"Recover")

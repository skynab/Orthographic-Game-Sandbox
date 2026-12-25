extends BossState
## Rears up with a ring marking the danger zone, then slams down: everything
## inside the ring gets hit. Then a long recovery, the best time to punish it.

@export var windup := 0.9
@export var radius := 4.5
@export var damage := 2
@export var knockback := 11.0
@export var recover_time := 1.4

var _t := 0.0
var _slammed := false


func enter(_msg: Dictionary) -> void:
	_t = 0.0
	_slammed = false
	ring.visible = true
	(ring.get_child(0) as MeshInstance3D).material_override = Settings.warning_material()
	ring.scale = Vector3.ONE * radius
	AudioManager.play_sfx_at(&"telegraph", enemy.global_position, -2.0, 0.6)


func exit() -> void:
	ring.visible = false
	model.lift = 0.0
	GameFeel.set_tint(enemy.visual, Color(0, 0, 0, 0))


func physics_update(delta: float) -> void:
	_t += delta
	enemy.brake(delta)
	if not _slammed:
		var k := clampf(_t / scaled(windup), 0.0, 1.0)
		model.lift = k
		GameFeel.set_tint(enemy.visual, Color(1.0, 0.4, 0.2, 0.25 + 0.35 * absf(sin(_t * 16.0))))
		if _t >= scaled(windup):
			_slammed = true
			model.lift = 0.0
			ring.visible = false
			GameFeel.set_tint(enemy.visual, Color(0, 0, 0, 0))
			AudioManager.play_sfx_at(&"slam", enemy.global_position, 2.0, 1.0, 0.0)
			GameFeel.shake(8.0)
			GameFeel.hitstop(0.06)
			slam_hitbox.begin()
			if enemy.has_target():
				var away := -enemy.direction_to_target()
				slam_hitbox.strike(DamageInfo.create(damage, -away * knockback, enemy))
			_t = 0.0
	elif _t >= 0.1:
		machine.transition_to(&"Recover", {"duration": recover_time})

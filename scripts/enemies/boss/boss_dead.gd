extends BossState
## A drawn-out death: sputtering flashes and shakes, then it collapses.

@export var duration := 2.2

var _t := 0.0
var _next_pop := 0.0


func enter(_msg: Dictionary) -> void:
	_t = 0.0
	_next_pop = 0.0
	enemy.hide_telegraph()
	ring.visible = false
	enemy.hurtbox.set_deferred(&"monitorable", false)
	AudioManager.play_sfx_at(&"boss_down", enemy.global_position, 2.0, 1.0, 0.0)
	model.glow = 1.0
	for other in get_tree().get_nodes_in_group("enemy"):
		if other != enemy and other is Enemy:
			other.health.take_damage(DamageInfo.create(99, Vector3.ZERO, null))


func physics_update(delta: float) -> void:
	_t += delta
	enemy.brake(delta, 30.0)
	if _t >= _next_pop and _t < duration - 0.5:
		_next_pop = _t + 0.25
		GameFeel.flash(enemy.visual, Color(1, 0.9, 0.6, 1), 0.08)
		var spot := enemy.global_position + Vector3(randf_range(-1.5, 1.5), randf_range(1.0, 2.5), randf_range(-1.5, 1.5))
		Burst.spawn(spot, Color(1.0, 0.7, 0.3), 8, 7.0, 0.16, 0.5)
		Burst.spawn(spot, Color(0.3, 0.28, 0.3), 6, 6.0, 0.22, 0.9)
		GameFeel.shake(4.0)
		AudioManager.play_sfx_at(&"impact", enemy.global_position, 0.0, 0.6)
	enemy.visual.scale = Vector3.ONE * (1.0 - 0.6 * clampf((_t - (duration - 0.6)) / 0.6, 0.0, 1.0))
	if _t >= duration:
		enemy.queue_free()

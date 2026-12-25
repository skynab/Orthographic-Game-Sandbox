extends EnemyState
## Flash, shrink away, and free the node.

@export var duration := 0.25


func enter(_msg: Dictionary) -> void:
	enemy.super_armor = true
	enemy.hide_telegraph()
	AudioManager.play_sfx_at(&"enemy_die", enemy.global_position, -2.0)
	# Scrap flies: rusty bits and dark bits.
	Burst.spawn(enemy.global_position + Vector3.UP * 0.6, Color(0.6, 0.36, 0.22), 6, 6.0, 0.18, 0.8)
	Burst.spawn(enemy.global_position + Vector3.UP * 0.6, Color(0.22, 0.2, 0.22), 5, 5.0, 0.15, 0.8)
	enemy.hurtbox.set_deferred(&"monitorable", false)
	enemy.set_deferred(&"collision_layer", 0)
	enemy.set_deferred(&"collision_mask", Layers.WORLD)
	GameFeel.set_tint(enemy.visual, Color(1, 1, 1, 1))
	var tween := enemy.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(enemy.visual, "scale", Vector3(1.4, 0.05, 1.4), duration).set_ease(Tween.EASE_IN)
	tween.tween_callback(enemy.queue_free)


func physics_update(delta: float) -> void:
	enemy.brake(delta, 30.0)

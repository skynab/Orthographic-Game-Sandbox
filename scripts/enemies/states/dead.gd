extends EnemyState
## Flash, shrink away, and free the node.

@export var duration := 0.25


func enter(_msg: Dictionary) -> void:
	enemy.super_armor = true
	enemy.hide_telegraph()
	AudioManager.play_sfx(&"enemy_die", -2.0)
	enemy.hurtbox.set_deferred(&"monitorable", false)
	enemy.set_deferred(&"collision_layer", 0)
	enemy.set_deferred(&"collision_mask", Layers.WORLD)
	GameFeel.set_tint(enemy.visual, Color(1, 1, 1, 1))
	var tween := enemy.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(enemy.visual, "scale", Vector3(1.4, 0.05, 1.4), duration).set_ease(Tween.EASE_IN)
	tween.tween_callback(enemy.queue_free)


func physics_update(delta: float) -> void:
	enemy.brake(delta, 30.0)

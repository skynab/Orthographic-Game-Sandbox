extends PlayerState
## Out of health: collapse, then tell the level (EventBus.player_died) after a beat.

@export var report_delay := 1.2

var _t := 0.0
var _reported := false


func enter(_msg: Dictionary) -> void:
	_t = 0.0
	_reported = false
	player.velocity = Vector3.ZERO
	player.hurtbox.set_deferred(&"monitorable", false)
	player.aim_line.visible = false
	var tween := player.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(player.visual, "rotation:x", -PI / 2.0, 0.25).set_ease(Tween.EASE_IN)


func physics_update(delta: float) -> void:
	_t += delta
	player.velocity.x = 0.0
	player.velocity.z = 0.0
	if not _reported and _t >= report_delay:
		_reported = true
		# Whoever spawns next starts fresh.
		GameState.player_health = -1
		GameState.player_ammo = -1.0
		GameState.player_medkits = -1
		EventBus.player_died.emit()

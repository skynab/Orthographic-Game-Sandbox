extends EnemyState
## Wind-up before an attack: stop, glow, and draw the attack's path on the floor.
## Tracks the target for most of the wind-up, then locks the direction so the
## player can read it and dodge. Hitting the enemy now staggers it (cancels).

@export var duration := 0.5
## Fraction of the wind-up spent tracking before the direction locks.
@export var track_fraction := 0.7
@export var marker_length := 3.5
@export var marker_width := 0.9
@export var glow := Color(1.0, 0.45, 0.2)

var _t := 0.0
var _direction := Vector3.FORWARD
var _duration := 0.5


func enter(_msg: Dictionary) -> void:
	_t = 0.0
	_duration = duration * Settings.windup_scale()
	_direction = enemy.direction_to_target() if enemy.has_target() else enemy.facing
	enemy.face(_direction, 0.0, true)
	enemy.show_telegraph(_direction, marker_length, marker_width)
	AudioManager.play_sfx_at(&"telegraph", enemy.global_position, -6.0)


func exit() -> void:
	enemy.hide_telegraph()
	GameFeel.set_tint(enemy.visual, Color(0, 0, 0, 0))


func physics_update(delta: float) -> void:
	_t += delta
	enemy.brake(delta)
	if _t < _duration * track_fraction and enemy.has_target():
		_direction = enemy.direction_to_target()
		enemy.face(_direction, 0.0, true)
		enemy.show_telegraph(_direction, marker_length, marker_width)
	enemy.set_windup(clampf(_t / _duration, 0.0, 1.0))
	var pulse := 0.35 + 0.3 * absf(sin(_t * 18.0))
	GameFeel.set_tint(enemy.visual, Color(glow.r, glow.g, glow.b, pulse))
	if _t >= _duration:
		machine.transition_to(&"Attack", {"direction": _direction})

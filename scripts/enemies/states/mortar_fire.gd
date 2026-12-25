extends EnemyState
## The mortar's attack: lob `shells` rounds, one where the target stands and
## the rest scattered around it, a beat apart. Each marks its landing spot
## (see MortarShell), so there's time to move. Needs no line of sight.

@export var shells := 3
@export var spacing := 0.22
## How far the extra shells land from the target, beyond a blast's radius
## (so only the first one covers where the target stands).
@export var scatter := 1.4
@export var fuse := 1.2

var _t := 0.0
var _fired := 0
var _aim := Vector3.ZERO
var _rng := RandomNumberGenerator.new()


func enter(_msg: Dictionary) -> void:
	_t = 0.0
	_fired = 0
	_aim = enemy.target.global_position if enemy.has_target() else enemy.global_position + enemy.facing * 6.0
	enemy.face(_aim - enemy.global_position, 0.0, true)


func physics_update(delta: float) -> void:
	_t += delta
	enemy.brake(delta)
	enemy.visual.scale = enemy.visual.scale.lerp(Vector3.ONE, 1.0 - exp(-12.0 * delta))
	while _fired < shells and _t >= _fired * spacing:
		_lob()
	if _fired >= shells and _t >= shells * spacing + 0.15:
		enemy.visual.scale = Vector3.ONE
		machine.transition_to(&"Recover")


func _lob() -> void:
	var spot := _aim
	if _fired > 0:
		var angle := _rng.randf() * TAU
		var clear := MortarShell.BLAST_RADIUS + 0.6  # just outside the first blast
		spot += Vector3(cos(angle), 0.0, sin(angle)) * _rng.randf_range(clear, clear + scatter)
	_fired += 1
	var shell := MortarShell.new()
	shell.fuse = fuse
	shell.shooter = enemy
	var parent: Node = SceneLoader.current_level if SceneLoader.current_level else enemy.get_parent()
	parent.add_child(shell)
	shell.global_position = Vector3(spot.x, enemy.global_position.y, spot.z)
	enemy.visual.scale = Vector3(1.08, 0.88, 1.08)
	AudioManager.play_sfx_at(&"thump", enemy.global_position, -4.0)

extends BossState
## The Dredger's mud drum: it rears back and lobs a barrage of shells (see
## MortarShell), one where the target stands and the rest scattered around,
## more of them each phase.

@export var windup := 0.6
@export var shells_per_phase := PackedInt32Array([4, 5, 7])
@export var spacing := 0.14
@export var scatter := 4.0
@export var fuse := 1.3
@export var recover_time := 1.2

var _t := 0.0
var _fired := 0
var _count := 0
var _aim := Vector3.ZERO
var _rng := RandomNumberGenerator.new()


func enter(_msg: Dictionary) -> void:
	_t = 0.0
	_fired = 0
	_count = shells_per_phase[clampi(phase() - 1, 0, shells_per_phase.size() - 1)]
	model.glow = 1.0
	AudioManager.play_sfx_at(&"telegraph", enemy.global_position, -3.0, 0.5)


func exit() -> void:
	model.lift = 0.0
	model.glow = 0.3


func physics_update(delta: float) -> void:
	_t += delta
	enemy.brake(delta)
	if _t < scaled(windup):
		model.lift = clampf(_t / scaled(windup), 0.0, 1.0) * 0.5
		if enemy.has_target():
			enemy.face(enemy.direction_to_target(), delta)
			_aim = enemy.target.global_position
		return
	model.lift = 0.0
	while _fired < _count and _t - scaled(windup) >= _fired * spacing:
		_lob()
	if _fired >= _count and _t - scaled(windup) >= _count * spacing + 0.1:
		machine.transition_to(&"Recover", {"duration": recover_time})


func _lob() -> void:
	var spot := _aim
	if _fired > 0:
		var angle := _rng.randf() * TAU
		var clear := MortarShell.BLAST_RADIUS + 0.6
		spot += Vector3(cos(angle), 0.0, sin(angle)) * _rng.randf_range(clear, clear + scatter)
	_fired += 1
	var shell := MortarShell.new()
	shell.fuse = fuse
	shell.shooter = enemy
	var parent: Node = SceneLoader.current_level if SceneLoader.current_level else enemy.get_parent()
	parent.add_child(shell)
	shell.global_position = Vector3(spot.x, enemy.global_position.y, spot.z)
	AudioManager.play_sfx_at(&"thump", enemy.global_position, -2.0, 0.8)
	GameFeel.shake(1.5)

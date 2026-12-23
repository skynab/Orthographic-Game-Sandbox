extends BossState
## Lumbers toward the player for a moment, then picks the next attack: a slam
## when close, otherwise the next ranged move in the phase's rotation.

@export var think_time := 0.6
@export var slam_range := 5.0

var _t := 0.0
var _rotation_index := 0


func enter(_msg: Dictionary) -> void:
	_t = 0.0


func physics_update(delta: float) -> void:
	_t += delta
	if not enemy.has_target():
		enemy.brake(delta)
		return
	enemy.navigate_toward(enemy.target.global_position, enemy.move_speed, delta)
	if _t < think_time / float(phase()):
		return
	if enemy.distance_to_target() <= slam_range:
		machine.transition_to(&"Slam")
		return
	var moves: Array[StringName] = [&"Spray"]
	if phase() >= 2:
		moves = [&"Spray", &"Summon", &"Spray"]
	if phase() >= 3:
		moves = [&"Charge", &"Spray", &"Summon", &"Charge"]
	var move: StringName = moves[_rotation_index % moves.size()]
	_rotation_index += 1
	if move == &"Summon" and get_tree().get_nodes_in_group("enemy").size() > 4:
		move = &"Spray"
	machine.transition_to(move)

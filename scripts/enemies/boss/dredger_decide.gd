extends BossState
## The Dredger's brain: grind toward the target for a moment, then the next
## attack in this phase's rotation. A slam if you're right up close; a claw
## sweep only within reach (otherwise a charge or a barrage instead).

@export var think_time := 0.7
@export var slam_range := 3.6
@export var sweep_range := 7.0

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
	if _t < think_time / (1.0 + 0.3 * (phase() - 1)):
		return
	var distance := enemy.distance_to_target()
	if distance <= slam_range:
		machine.transition_to(&"Slam")
		return
	var moves: Array[StringName] = [&"Sweep", &"Barrage"]
	if phase() >= 2:
		moves = [&"Sweep", &"Barrage", &"Summon", &"Barrage"]
	if phase() >= 3:
		moves = [&"Charge", &"Sweep", &"Barrage", &"Summon", &"Charge"]
	var move: StringName = moves[_rotation_index % moves.size()]
	_rotation_index += 1
	if move == &"Sweep" and distance > sweep_range:
		move = &"Charge" if phase() >= 2 else &"Barrage"
	if move == &"Summon" and get_tree().get_nodes_in_group("enemy").size() > 5:
		move = &"Barrage"
	machine.transition_to(move)

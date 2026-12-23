extends PlayerState
## Three-hit combo. Each swing: a short wind-up, a live window where the hitbox
## strikes, then recovery. An attack press during a swing (buffered) chains the
## next hit once recovery starts. Dash cancels anything except the live frames.
## Every hit refills some gun ammo.

@export var windup := 0.05
@export var active := 0.08
@export var recovery := 0.2
@export var final_recovery := 0.32
@export var damage: Array[int] = [1, 1, 2]
@export var knockback := 4.0
@export var final_knockback := 9.0
@export var lunge_speed := 7.0
@export var lunge_time := 0.1
@export var hitstop := 0.045
@export var shake := 1.5

## 0-based index of the current swing in the combo.
var combo_index := 0

var _t := 0.0
var _direction := Vector3.FORWARD
var _queued := false


func enter(_msg: Dictionary) -> void:
	combo_index = 0
	_start_swing()


func exit() -> void:
	player.slash.visible = false
	player.model.attack_pose = 0.0


func physics_update(delta: float) -> void:
	_t += delta
	var live := _t >= windup and _t < windup + active

	if _t < lunge_time:
		player.velocity.x = _direction.x * lunge_speed
		player.velocity.z = _direction.z * lunge_speed
	else:
		player.apply_movement(Vector3.ZERO, 0.0, delta)

	player.slash.visible = live
	player.model.attack_pose = 1.0 if _t < windup + active + 0.05 else maxf(0.0, player.model.attack_pose - delta * 6.0)
	if live:
		var is_final := combo_index == damage.size() - 1
		var push := _direction * (final_knockback if is_final else knockback)
		var info := DamageInfo.create(damage[combo_index], push, player)
		info.heavy = is_final
		var hits := player.melee_hitbox.strike(info)
		if hits > 0:
			AudioManager.play_sfx(&"hit", 0.0, 0.85 if is_final else 1.0)
			player.add_ammo(player.ammo_per_hit * hits)
			GameFeel.hitstop(hitstop * (1.6 if is_final else 1.0))
			GameFeel.shake(shake * (2.0 if is_final else 1.0))

	if not live and player.try_dash():
		return
	if player.input_buffer.consume(&"attack"):
		_queued = true

	var recovering := _t >= windup + active
	if _queued and recovering and combo_index < damage.size() - 1:
		combo_index += 1
		_start_swing()
		return
	var swing_length := windup + active + (final_recovery if combo_index == damage.size() - 1 else recovery)
	if _t >= swing_length:
		machine.transition_to(&"Move")


func _start_swing() -> void:
	_t = 0.0
	_queued = false
	_direction = player.attack_direction()
	player.face(_direction, 0.0, true)
	player.attack_pivot.rotation.y = Player.yaw_of(_direction)
	# Alternate the slash angle so consecutive swings read as different strokes.
	player.slash.rotation.y = deg_to_rad([20.0, -20.0, 0.0][combo_index % 3])
	player.melee_hitbox.begin()
	player.visual.scale = Vector3(1.15, 0.9, 1.1)
	AudioManager.play_sfx(&"swing", -3.0, 1.0 + 0.1 * combo_index)

class_name PlayerDashState
extends PlayerState
## A short burst with invulnerability.
##
## Chaining: press dash again in the chain window, which covers the last
## `chain_window_before_end` seconds of a dash and the first
## `chain_window_after_end` seconds after it, to dash again immediately, up to
## `max_chain` in a row. Pressing earlier than the window breaks the chain, so
## mashing doesn't work. After a chain ends, `cooldown` applies; a press during
## the cooldown is buffered (InputBuffer.buffer_time) and fires when it ends.

@export_group("Motion")
@export var dash_speed := 20.0
@export var duration := 0.15
@export var cooldown := 0.3

@export_group("Chain")
@export var max_chain := 3
@export var chain_window_before_end := 0.06
@export var chain_window_after_end := 0.08
## How early (seconds) a press may land before the window opens and still count.
@export var chain_press_buffer := 0.04
@export var punish_early_press := true

@export_group("Effects")
@export var ghost_interval := 0.03
@export var ghost_lifetime := 0.18
@export var ghost_color := Color(1.0, 0.5, 0.4, 0.5)
@export var stretch := Vector3(0.8, 0.9, 1.35)

## Dashes in the current chain (1 = a single dash).
var chain_count := 0

var _direction := Vector3.FORWARD
var _time_left := 0.0
var _last_end := -INF
var _cooldown_until := 0.0
var _chain_broken := false
var _ghost_timer := 0.0
var _ghost_mesh := CapsuleMesh.new()


## Called by other states each tick. Starts a dash (or chains one) if a press
## is waiting and the timing allows it.
func try_begin() -> bool:
	var now := player.input_buffer.time
	var in_grace := now - _last_end <= chain_window_after_end
	if in_grace and _can_chain():
		if player.input_buffer.consume(&"dash", chain_press_buffer):
			machine.transition_to(&"Dash", {"chain": true})
			return true
		return false
	if now < _cooldown_until:
		return false
	if player.input_buffer.consume(&"dash"):
		machine.transition_to(&"Dash", {"chain": false})
		return true
	return false


func enter(msg: Dictionary) -> void:
	chain_count = chain_count + 1 if msg.get("chain", false) else 1
	_chain_broken = false
	_time_left = duration

	var input := player.get_move_input()
	_direction = input.normalized() if input.length() > 0.1 else player.facing
	player.face(_direction, 0.0, true)
	player.velocity.x = _direction.x * dash_speed
	player.velocity.z = _direction.z * dash_speed
	player.camera_look_ahead = _direction * player.look_ahead_move
	player.is_invulnerable = true
	# Pass through enemies' bodies, not just their attacks.
	player.collision_mask = Layers.WORLD
	player.visual.scale = stretch

	_ghost_timer = ghost_interval
	_spawn_ghost()
	AudioManager.play_sfx(&"dash", -2.0, 1.0 + 0.08 * (chain_count - 1))


func exit() -> void:
	player.is_invulnerable = false
	player.collision_mask = Layers.WORLD | Layers.ENEMY
	_last_end = player.input_buffer.time
	_cooldown_until = _last_end + cooldown


func physics_update(delta: float) -> void:
	_time_left -= delta
	player.velocity.x = _direction.x * dash_speed
	player.velocity.z = _direction.z * dash_speed

	_ghost_timer -= delta
	if _ghost_timer <= 0.0:
		_ghost_timer += ghost_interval
		_spawn_ghost()

	if _time_left <= chain_window_before_end + 0.0001:
		if _can_chain() and player.input_buffer.consume(&"dash", chain_press_buffer):
			machine.transition_to(&"Dash", {"chain": true})
			return
	elif punish_early_press and player.input_buffer.consume(&"dash", 0.0):
		_chain_broken = true

	if _time_left <= 0.0001:
		_finish()


func _can_chain() -> bool:
	return chain_count < max_chain and not _chain_broken


func _finish() -> void:
	# Leave the dash at run speed if a direction is held, else slide to a stop.
	var input := player.get_move_input()
	var carry := input * player.move_speed if input.length() > 0.1 else _direction * player.move_speed * 0.5
	player.velocity.x = carry.x
	player.velocity.z = carry.z
	machine.transition_to(&"Aim" if Input.is_action_pressed("shoot") else &"Move")


func _spawn_ghost() -> void:
	var level := player.get_parent()
	if level == null:
		return
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = ghost_color

	_ghost_mesh.radius = 0.3
	_ghost_mesh.height = 1.7
	var ghost := MeshInstance3D.new()
	ghost.mesh = _ghost_mesh
	ghost.material_override = material
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ghost.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	level.add_child(ghost)
	ghost.global_position = player.global_position + Vector3.UP * 0.85

	var tween := ghost.create_tween()
	tween.tween_property(material, "albedo_color:a", 0.0, ghost_lifetime)
	tween.tween_callback(ghost.queue_free)

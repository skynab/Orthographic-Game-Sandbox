extends BossState
## The Dredger winds its claw back and marks a wide wedge in front of it, then
## sweeps the claw across: anything in the wedge is hit. Back off, get behind
## it, or dash through the swing.

@export var windup := 0.9
@export var radius := 6.5
@export var arc_degrees := 140.0
@export var damage := 2
@export var knockback := 11.0
@export var swing_time := 0.25
@export var recover_time := 1.0

var _t := 0.0
var _swung := false
var _direction := Vector3.FORWARD
var _fan: MeshInstance3D


func _ready() -> void:
	_fan = MeshInstance3D.new()
	_fan.name = "SweepFan"
	_fan.mesh = _fan_mesh()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(1.0, 0.3, 0.22, 0.4)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_fan.material_override = material
	_fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fan.position.y = 0.09  # above floor decals
	_fan.visible = false
	owner.add_child.call_deferred(_fan)


func _fan_mesh() -> ArrayMesh:
	var points := PackedVector3Array()
	var steps := 16
	var half := deg_to_rad(arc_degrees) / 2.0
	for i in steps:
		var a0 := lerpf(-half, half, float(i) / steps)
		var a1 := lerpf(-half, half, float(i + 1) / steps)
		points.append(Vector3.ZERO)
		points.append(Vector3(-sin(a1), 0.0, -cos(a1)) * radius)
		points.append(Vector3(-sin(a0), 0.0, -cos(a0)) * radius)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func enter(_msg: Dictionary) -> void:
	_t = 0.0
	_swung = false
	_direction = enemy.direction_to_target() if enemy.has_target() else enemy.facing
	enemy.face(_direction, 0.0, true)
	_fan.visible = true
	_fan.rotation.y = Player.yaw_of(_direction)
	(_fan.material_override as StandardMaterial3D).albedo_color = Settings.warning_color(Color(1.0, 0.3, 0.22, 0.4))
	AudioManager.play_sfx_at(&"telegraph", enemy.global_position, -2.0, 0.65)


func exit() -> void:
	_fan.visible = false
	_swing(0.0)
	GameFeel.set_tint(enemy.visual, Color(0, 0, 0, 0))


func physics_update(delta: float) -> void:
	_t += delta
	enemy.brake(delta)
	var wind := scaled(windup) / (1.0 + 0.25 * (phase() - 1))
	if not _swung:
		if _t < wind * 0.6 and enemy.has_target():
			_direction = enemy.direction_to_target()
			enemy.face(_direction, 0.0, true)
			_fan.rotation.y = Player.yaw_of(_direction)
		_swing(-clampf(_t / wind, 0.0, 1.0))
		GameFeel.set_tint(enemy.visual, Color(1.0, 0.4, 0.2, 0.2 + 0.3 * absf(sin(_t * 16.0))))
		if _t >= wind:
			_swung = true
			_t = 0.0
			_fan.visible = false
			GameFeel.set_tint(enemy.visual, Color(0, 0, 0, 0))
			AudioManager.play_sfx_at(&"swing", enemy.global_position, 4.0, 0.5)
		return
	_swing(lerpf(-1.0, 1.0, clampf(_t / swing_time, 0.0, 1.0)))
	if _t >= swing_time * 0.5 and _t - delta < swing_time * 0.5:
		_strike()
	if _t >= swing_time + 0.05:
		machine.transition_to(&"Recover", {"duration": recover_time})


func _swing(amount: float) -> void:
	var dredger := model as DredgerModel
	if dredger:
		dredger.arm_swing = amount


func _strike() -> void:
	GameFeel.shake(5.0)
	AudioManager.play_sfx_at(&"slam", enemy.global_position, 0.0, 1.4)
	var player := enemy.target as Player
	if player == null or not enemy.has_target():
		return
	var offset := player.global_position - enemy.global_position
	offset.y = 0.0
	if offset.length() > radius + 0.4:
		return
	if rad_to_deg(_direction.angle_to(offset.normalized())) > arc_degrees / 2.0 and offset.length() > 1.5:
		return
	var push := (offset.normalized() + _direction.cross(Vector3.UP) * -0.6).normalized() * knockback
	player.hurtbox.receive(DamageInfo.create(damage, push, enemy))

class_name MortarShell
extends Node3D
## A mortar round on its way down. Put it where it will land: a red ring marks
## the blast area and fills in over `fuse` seconds while the shell falls into
## view, then it bursts. The blast hurts every Hurtbox in `radius` (the player,
## and other enemies too: lure them in). A dash still passes through it.

## The blast radius shells use unless told otherwise (shooters aim around it).
const BLAST_RADIUS := 1.7

@export var fuse := 1.2
@export var radius := BLAST_RADIUS
@export var damage := 2
@export var knockback := 9.0

## Who fired it (for the damage info; null is fine).
var shooter: Node

var _t := 0.0
var _burst := false
var _fill: MeshInstance3D
var _ring: MeshInstance3D
var _shell: MeshInstance3D
var _flash: MeshInstance3D
var _scorch: MeshInstance3D


func _ready() -> void:
	add_to_group("mortar_shell")
	fuse *= Settings.windup_scale()
	# Above the thickest floor decals (puddles, crusts, a dam's concrete: up to 6 cm).
	var ring_color := Settings.warning_color(Color(1.0, 0.25, 0.2, 0.35))
	if Settings.high_contrast:
		ring_color = Color(ring_color.darkened(0.55), 0.85)  # the fill grows over it in full yellow
	_ring = _disc(radius, 0.085, ring_color)
	_fill = _disc(radius, 0.095, Settings.warning_color(Color(1.0, 0.3, 0.2, 0.5)))
	_fill.scale = Vector3(0.05, 1.0, 0.05)
	var shell_mesh := CylinderMesh.new()
	shell_mesh.top_radius = 0.06
	shell_mesh.bottom_radius = 0.16
	shell_mesh.height = 0.5
	shell_mesh.radial_segments = 6
	_shell = MeshInstance3D.new()
	_shell.mesh = shell_mesh
	_shell.material_override = ToonMaterials.get_material(Color(0.22, 0.22, 0.2))
	_shell.visible = false
	add_child(_shell)
	AudioManager.play_sfx_at(&"whistle", global_position, -8.0)


func _disc(r: float, y: float, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = 0.02
	mesh.radial_segments = 20
	mesh.rings = 1
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	var disc := MeshInstance3D.new()
	disc.mesh = mesh
	disc.material_override = material
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.position.y = y
	add_child(disc)
	return disc


func _physics_process(delta: float) -> void:
	_t += delta
	if not _burst:
		var progress := clampf(_t / fuse, 0.0, 1.0)
		_fill.scale = Vector3(maxf(progress, 0.05), 1.0, maxf(progress, 0.05))
		var fall_start := fuse - 0.45
		if _t >= fall_start:
			_shell.visible = true
			_shell.position.y = lerpf(10.0, 0.2, clampf((_t - fall_start) / 0.45, 0.0, 1.0))
		if _t >= fuse:
			_explode()
		return
	var after := _t - fuse
	if _flash:
		var grow := clampf(after / 0.22, 0.0, 1.0)
		_flash.scale = Vector3.ONE * lerpf(0.4, radius * 1.15, grow)
		(_flash.material_override as StandardMaterial3D).albedo_color.a = 1.0 - grow
		if grow >= 1.0:
			_flash.queue_free()
			_flash = null
	(_scorch.material_override as StandardMaterial3D).albedo_color.a = 0.5 * (1.0 - clampf((after - 1.0) / 2.0, 0.0, 1.0))
	if after > 3.0:
		queue_free()


func _explode() -> void:
	_burst = true
	_ring.queue_free()
	_fill.queue_free()
	_shell.queue_free()
	_scorch = _disc(radius * 0.7, 0.085, Color(0.08, 0.06, 0.05, 0.5))
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 1.4
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(1.0, 0.7, 0.3, 1.0)
	_flash = MeshInstance3D.new()
	_flash.mesh = sphere
	_flash.material_override = material
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash.position.y = 0.4
	add_child(_flash)
	AudioManager.play_sfx_at(&"slam", global_position, -3.0, 1.3)
	GameFeel.shake(3.5)
	var shape := SphereShape3D.new()
	shape.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis(), global_position + Vector3.UP * 0.6)
	query.collision_mask = Layers.PLAYER_HURTBOX | Layers.ENEMY_HURTBOX
	query.collide_with_areas = true
	query.collide_with_bodies = false
	for hit in get_world_3d().direct_space_state.intersect_shape(query, 16):
		var hurtbox := hit.collider as Hurtbox
		if hurtbox == null:
			continue
		var away := hurtbox.global_position - global_position
		away.y = 0.0
		away = away.normalized() if away.length() > 0.05 else Vector3.BACK
		hurtbox.receive(DamageInfo.create(damage, away * knockback, self))

class_name RoofGun
extends Node3D
## The Crawler's roof gun (the "roof_gun" upgrade), manned during a road chase
## (RoadChase sets `active`). Aim with the mouse, or the right stick; on a
## gamepad with the stick at rest it swings to the nearest raider. Hold
## vehicle_fire to fire. Bolts are hitscan: the nearest raider close to the
## line (and not behind a rock) takes a hit, and a tracer flashes along it.
## Level 2 fires faster.

const RANGE := 32.0
## How far from the line of fire a raider can be and still be hit.
const HIT_RADIUS := 1.5
const INTERVALS := [0.24, 0.24, 0.15]
const TRACER := Color(1.0, 0.86, 0.4)

var active := false:
	set(value):
		active = value
		if _reticle:
			_reticle.visible = value
## Where the gun points (flat, world space).
var aim_direction := Vector3.FORWARD
## Bolts fired and hits landed, for the chase's tally (and tests).
var shots := 0
var hits := 0

var _cooldown := 0.0
var _turret: Node3D
var _muzzle: Node3D
var _reticle: MeshInstance3D
static var _tracer_material: StandardMaterial3D


func _ready() -> void:
	_build_model()
	visible = GameState.upgrade_level(&"roof_gun") > 0


func level() -> int:
	return GameState.upgrade_level(&"roof_gun")


func muzzle_position() -> Vector3:
	return _muzzle.global_position


func _physics_process(delta: float) -> void:
	visible = level() > 0
	_cooldown -= delta
	if not active or not visible:
		return
	_update_aim()
	_turret.global_rotation.y = lerp_angle(_turret.global_rotation.y, Player.yaw_of(aim_direction), 1.0 - exp(-18.0 * delta))
	var in_control := not Dialogue.is_active and not SceneLoader.is_traveling
	if in_control and Input.is_action_pressed("vehicle_fire") and _cooldown <= 0.0:
		fire()


## Fire one bolt along `aim_direction`. Returns the raider it hit, if any.
func fire() -> Raider:
	_cooldown = INTERVALS[clampi(level(), 0, INTERVALS.size() - 1)]
	shots += 1
	var origin := muzzle_position()
	var direction := aim_direction
	direction.y = 0.0
	direction = direction.normalized()
	var reach := RANGE
	# Rocks and walls stop a bolt.
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * RANGE, Layers.WORLD)
	var blocked := get_world_3d().direct_space_state.intersect_ray(query)
	if not blocked.is_empty():
		reach = origin.distance_to(blocked.position)
	var best: Raider = null
	var best_along := reach
	for node in get_tree().get_nodes_in_group("raider"):
		var raider := node as Raider
		var offset := raider.global_position - origin
		offset.y = 0.0
		var along := offset.dot(direction)
		if along <= 0.0 or along >= best_along:
			continue
		if (offset - direction * along).length() < HIT_RADIUS:
			best = raider
			best_along = along
	var end := origin + direction * best_along
	_spawn_tracer(origin, end)
	Burst.spawn(origin, TRACER, 3, 3.0, 0.07, 0.12, 0.0)
	AudioManager.play_sfx(&"shot", -6.0, 1.35)
	GameFeel.rumble(0.12, 0.04)
	if best:
		hits += 1
		best.take_hit(1)
	return best


func _update_aim() -> void:
	if InputMode.using_gamepad:
		var stick := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
		if stick.length() > 0.2:
			aim_direction = _screen_to_world(stick).normalized()
			_place_reticle(muzzle_position() + aim_direction * 12.0)
			return
		var nearest := nearest_raider()
		if nearest:
			var to := nearest.global_position - muzzle_position()
			to.y = 0.0
			aim_direction = to.normalized()
			_place_reticle(nearest.global_position)
		else:
			_place_reticle(muzzle_position() + aim_direction * 12.0)
		return
	var cam := get_viewport().get_camera_3d() as PixelCamera
	if cam == null:
		return
	var ground_y := global_position.y - 1.0
	var hit: Variant = cam.root_to_ground(InputMode.mouse_position, ground_y)
	if hit is Vector3:
		var to_hit: Vector3 = hit - muzzle_position()
		to_hit.y = 0.0
		if to_hit.length() > 0.3:
			aim_direction = to_hit.normalized()
		_place_reticle(hit)


## The closest raider in range, or null.
func nearest_raider() -> Raider:
	var best: Raider = null
	var best_distance := RANGE
	for node in get_tree().get_nodes_in_group("raider"):
		var distance := (node as Node3D).global_position.distance_to(muzzle_position())
		if distance < best_distance:
			best = node as Raider
			best_distance = distance
	return best


func _place_reticle(at: Vector3) -> void:
	_reticle.global_position = Vector3(at.x, global_position.y - 1.2, at.z)


func _screen_to_world(input: Vector2) -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return Vector3(input.x, 0.0, input.y)
	var right := cam.global_transform.basis.x
	var forward := -cam.global_transform.basis.z
	right.y = 0.0
	forward.y = 0.0
	return right.normalized() * input.x - forward.normalized() * input.y


func _spawn_tracer(from: Vector3, to: Vector3) -> void:
	var level_root := SceneLoader.current_level
	if level_root == null:
		return
	if _tracer_material == null:
		_tracer_material = StandardMaterial3D.new()
		_tracer_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_tracer_material.albedo_color = TRACER
	var length := from.distance_to(to)
	if length < 0.2:
		return
	var tracer := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.12, 0.12, length)
	tracer.mesh = mesh
	tracer.material_override = _tracer_material
	tracer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tracer.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	level_root.add_child(tracer)
	tracer.global_position = (from + to) * 0.5
	tracer.look_at(to, Vector3.UP)
	var tween := tracer.create_tween()
	tween.tween_interval(0.05)
	tween.tween_callback(tracer.queue_free)


func _build_model() -> void:
	var gunmetal := Color(0.24, 0.24, 0.27)
	ToonMaterials.cylinder(self, 0.42, 0.18, Vector3(0, 0.09, 0), gunmetal.darkened(0.2), 8)
	_turret = ToonMaterials.pivot(self, Vector3(0, 0.18, 0), "Turret")
	ToonMaterials.box(_turret, Vector3(0.6, 0.34, 0.66), Vector3(0, 0.17, 0.05), gunmetal)
	ToonMaterials.box(_turret, Vector3(0.66, 0.24, 0.08), Vector3(0, 0.3, -0.3), Color(0.55, 0.45, 0.3))
	ToonMaterials.box(_turret, Vector3(0.12, 0.12, 0.9), Vector3(0.12, 0.2, -0.65), gunmetal.darkened(0.35))
	ToonMaterials.box(_turret, Vector3(0.12, 0.12, 0.9), Vector3(-0.12, 0.2, -0.65), gunmetal.darkened(0.35))
	_muzzle = ToonMaterials.pivot(_turret, Vector3(0, 0.2, -1.12), "Muzzle")
	# The aim reticle: a flat ring on the ground, only shown while manned.
	var ring := TorusMesh.new()
	ring.inner_radius = 0.55
	ring.outer_radius = 0.75
	ring.rings = 12
	ring.ring_segments = 4
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.7, 0.3)
	material.no_depth_test = true
	material.render_priority = 2
	_reticle = MeshInstance3D.new()
	_reticle.mesh = ring
	_reticle.material_override = material
	_reticle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_reticle.top_level = true
	_reticle.visible = false
	add_child(_reticle)

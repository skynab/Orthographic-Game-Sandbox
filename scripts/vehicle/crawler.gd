class_name Crawler
extends CharacterBody3D
## The courier's land-crawler, driven on the overworld.
##
## Arcade handling: throttle and brake push the forward speed, steering turns
## the heading (faster at speed, none when stopped), and grip pulls sideways
## slip back toward zero, so the handbrake (less grip) lets it slide. The ground
## (TerrainZone / Terrain) scales top speed, acceleration, drag, grip and fuel
## use. Fuel and hull live in GameState; with either at zero the Crawler limps.
## The hull shows on the model (CrawlerDamage): dents, holes and smoke, and
## here a rattle, a coughing engine, a flickering headlight and sparks.

@export_group("Engine")
@export var max_speed := 22.0
@export var acceleration := 9.0
@export var brake_deceleration := 26.0
@export var reverse_speed := 6.0
## Slowing per second while coasting (scaled by the ground's drag).
@export var rolling_drag := 1.5
## Top speed with an empty tank or a wrecked hull.
@export var limp_speed := 3.0

@export_group("Steering")
## Turn rate (radians/s) at or above `full_turn_speed`.
@export var turn_rate := 2.2
@export var full_turn_speed := 7.0
## How quickly sideways slip is killed (per second). Lower = slidier.
@export var grip := 12.0
@export var handbrake_grip := 1.6
@export var handbrake_drag := 9.0

@export_group("Wear")
@export var fuel_per_meter := 0.15
## Hitting something faster than this (m/s, into the surface) damages the hull.
@export var impact_threshold := 7.0
@export var impact_damage := 3.0

@export_group("Crew")
## With Juno aboard, a stopped Crawler gets patched up to this fraction of its hull...
@export var field_repair_limit := 0.6
## ...at this many hull points per second, after standing still this long.
@export var field_repair_rate := 6.0
@export var field_repair_delay := 1.5

@export_group("Interaction")
## Stops (PointOfInterest) and road events in this radius can be used...
@export var interact_reach := 4.5
## ...when going slower than this.
@export var interact_max_speed := 4.0

@export_group("Tread marks")
## The tracks the back wheels leave on the ground (TreadMarks). Alpha = strength.
@export var tread_color := TreadMarks.CRAWLER_COLOR
@export var tread_width := 0.4
## Metres a wheel rolls between track segments.
@export var tread_spacing := 0.5
## Skidding (the only marks a road takes): sliding sideways faster than this
## (m/s), braking hard above `skid_brake_speed`, or the handbrake at speed.
@export var skid_slip := 2.0
@export var skid_brake_speed := 5.0

@export_group("Headlights")
@export var headlight_range := 16.0
## The Wreckers' spotlight (a perk from Tobin's job), on the cab roof: mounted
## high and aimed farther ahead than the headlights, so it lights the ground
## well beyond them.
@export var spotlight_range := 24.0
@export var spotlight_pitch := -25.0

@export_group("Camera")
@export var look_ahead_scale := 0.45
@export var max_look_ahead := 9.0

## Where the tracks start: the back wheels, left and right (local x, z).
const TREAD_WHEELS := [Vector2(-1.1, 1.2), Vector2(1.1, 1.2)]

@onready var model: Node3D = $Model
@onready var _body: Node3D = $Model/Body
@onready var _wheels: Array[Node] = $Model/Wheels.get_children()

## Yaw in radians; 0 faces north (-Z).
var heading := 0.0
var forward_speed := 0.0
var lateral_speed := 0.0
var terrain := Terrain.DEFAULT
var throttle := 0.0
var steer := 0.0
var camera_look_ahead := Vector3.ZERO
var focused_interactable: Interactable
## The roof gun (shown once the upgrade is fitted; manned in a road chase).
var roof_gun: RoofGun
## Being winched across a river (WinchCrossing): no driving, no collisions.
var is_hauled := false
## The hull's marks and smoke on the model.
var damage: CrawlerDamage
## "Make camp for the night": offered when stopped after dark with nothing
## else in reach (NightCamp).
var camp_spot: Interactable

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _time := 0.0
var _impact_cooldown := 0.0
var _interact_block_until := 0.0
var _dust_timer := 0.0
var _rumble_timer := 0.0
var _headlights: Array[SpotLight3D] = []
var _lamps: Array[MeshInstance3D] = []
var _spotlight: SpotLight3D
var _spotlight_lamp: MeshInstance3D
var _reach_shape := SphereShape3D.new()
var _stopped_time := 0.0
var _repair_announced := false
var _engine: AudioStreamPlayer
var _treads: TreadLayer
var _rattle_timer := 0.0
var _cough_timer := 0.0
var _handbrake := false


func _ready() -> void:
	add_to_group("crawler")
	add_to_group("camera_target")
	add_to_group("spawn_target")
	add_to_group("interactor")
	heading = rotation.y
	ToonMaterials.add_keep_warm(self)
	model.add_child(CrawlerPaint.new())
	damage = CrawlerDamage.new()
	model.add_child(damage)
	camp_spot = Interactable.new()
	camp_spot.name = "CampSpot"
	camp_spot.prompt = "Make camp for the night"
	camp_spot.prompt_height = 3.4
	camp_spot.interacted.connect(func(_by: Node) -> void: NightCamp.begin(self))
	add_child(camp_spot)  # no shape: never found by the reach query, only offered below
	_ready_treads.call_deferred()
	roof_gun = RoofGun.new()
	roof_gun.name = "RoofGun"
	roof_gun.position = Vector3(0, 2.2, -0.8)
	_body.add_child(roof_gun)
	_body.add_child(FreightCrates.new())
	_build_headlights()
	_engine = AudioStreamPlayer.new()
	_engine.stream = AudioManager.engine_stream
	_engine.volume_db = -18.0
	_engine.bus = &"SFX"
	add_child(_engine)
	_engine.play()
	# The press that closes a road-event conversation mustn't start it again.
	EventBus.dialog_ended.connect(func(_id: StringName) -> void: _interact_block_until = _time + 0.25)


## Called by SceneLoader when arriving at a SpawnPoint.
func arrive_at(xform: Transform3D) -> void:
	global_position = xform.origin
	heading = Player.yaw_of(-xform.basis.z)
	rotation.y = heading
	velocity = Vector3.ZERO
	forward_speed = 0.0
	lateral_speed = 0.0
	reset_physics_interpolation()


## A WinchCrossing takes over: it moves the Crawler itself until end_haul().
func begin_haul() -> void:
	is_hauled = true
	velocity = Vector3.ZERO
	forward_speed = 0.0
	lateral_speed = 0.0
	throttle = 0.0
	focused_interactable = null  # no stale "[E] Winch across" while hauling
	$CollisionShape3D.set_deferred("disabled", true)
	set_physics_process(false)


func end_haul() -> void:
	is_hauled = false
	$CollisionShape3D.set_deferred("disabled", false)
	set_physics_process(true)
	_interact_block_until = _time + 0.4


## Face back the way you came, stopped (turning back at a checkpoint).
func turn_around() -> void:
	heading = wrapf(heading + PI, -PI, PI)
	rotation.y = heading
	velocity = Vector3.ZERO
	forward_speed = 0.0
	lateral_speed = 0.0
	reset_physics_interpolation()


func is_limping() -> bool:
	return GameState.crawler_fuel <= 0.0 or GameState.crawler_hull <= 0.0


func speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


## Heading as a yaw (for saving).
func facing_yaw() -> float:
	return heading


## Top speed on `ground`, with upgrades. Wide tires help everywhere but the road.
func top_speed(ground: Dictionary) -> float:
	var ground_speed := float(ground.speed)
	if ground_speed < 1.0:
		ground_speed = minf(1.0, ground_speed * (1.0 + GameState.upgrade_bonus(&"offroad")))
	return max_speed * (1.0 + GameState.upgrade_bonus(&"top_speed")) * ground_speed


func _physics_process(delta: float) -> void:
	_time += delta
	_impact_cooldown -= delta
	terrain = _sample_terrain()
	var ground := Terrain.get_params(terrain)
	var in_control := not Dialogue.is_active and not SceneLoader.is_traveling
	throttle = Input.get_action_strength("accelerate") - Input.get_action_strength("brake") if in_control else 0.0
	steer = Input.get_axis("steer_left", "steer_right") if in_control else 0.0
	var handbrake := in_control and Input.is_action_pressed("handbrake")
	_handbrake = handbrake

	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var fwd := _forward()
	forward_speed = flat.dot(fwd)
	lateral_speed = flat.dot(_right())

	_drive(ground, handbrake, not in_control, delta)

	# Steer, then let grip pull the new sideways slip back toward zero.
	var moving := fwd * forward_speed + _right() * lateral_speed
	var turn_factor := clampf(absf(forward_speed) / full_turn_speed, 0.0, 1.0)
	heading -= steer * turn_rate * turn_factor * signf(forward_speed) * delta
	rotation.y = heading
	forward_speed = moving.dot(_forward())
	lateral_speed = moving.dot(_right())
	var ground_grip := float(ground.grip)
	if ground_grip < 1.0:
		ground_grip = minf(1.0, ground_grip * (1.0 + GameState.upgrade_bonus(&"offroad") * 0.5))
	var grip_rate := (handbrake_grip if handbrake else grip) * ground_grip
	lateral_speed *= exp(-grip_rate * delta)

	var horizontal := _forward() * forward_speed + _right() * lateral_speed
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - _gravity * delta

	var before := global_position
	var pushed := Vector3(velocity.x, 0.0, velocity.z)
	move_and_slide()
	_check_impacts(pushed)
	_burn_fuel(ground, global_position.distance_to(before), delta)
	_field_repair(delta)
	_lay_tracks(ground)
	_animate(ground, delta)
	_update_focus()

	var look := Vector3(velocity.x, 0.0, velocity.z) * look_ahead_scale
	camera_look_ahead = look.limit_length(max_look_ahead)

	if focused_interactable and in_control and _time >= _interact_block_until \
			and Input.is_action_just_pressed("interact"):
		focused_interactable.interact(self)


func _drive(ground: Dictionary, handbrake: bool, parked: bool, delta: float) -> void:
	var top := top_speed(ground)
	if is_limping():
		top = minf(top, limp_speed)
	if parked:
		forward_speed = move_toward(forward_speed, 0.0, brake_deceleration * delta)
		return
	if throttle > 0.01:
		if forward_speed < -0.5:
			forward_speed = move_toward(forward_speed, 0.0, brake_deceleration * delta)
		elif forward_speed < top:
			var pull := acceleration * (1.0 + GameState.upgrade_bonus(&"accel"))
			forward_speed = minf(forward_speed + pull * float(ground.accel) * throttle * delta, top)
	elif throttle < -0.01:
		if forward_speed > 0.5:
			forward_speed = move_toward(forward_speed, 0.0, brake_deceleration * -throttle * delta)
		else:
			forward_speed = maxf(forward_speed - acceleration * 0.6 * -throttle * delta, -reverse_speed)
	# Rolling onto slower ground (or limping) bleeds off the extra speed.
	if forward_speed > top:
		forward_speed = move_toward(forward_speed, top, brake_deceleration * 0.5 * delta)
	# Drag only slows a coasting Crawler; under throttle the engine wins.
	if absf(throttle) <= 0.01:
		forward_speed = move_toward(forward_speed, 0.0, rolling_drag * float(ground.drag) * delta)
	if handbrake:
		forward_speed = move_toward(forward_speed, 0.0, handbrake_drag * delta)


func _check_impacts(pushed: Vector3) -> void:
	var worst := 0.0
	var where := global_position
	for i in get_slide_collision_count():
		var normal := get_slide_collision(i).get_normal()
		if normal.y > 0.7:
			continue  # the ground
		if -pushed.dot(normal) > worst:
			worst = -pushed.dot(normal)
			where = get_slide_collision(i).get_position()
	if worst > impact_threshold and _impact_cooldown <= 0.0:
		_impact_cooldown = 0.4
		var soften := 1.0 - clampf(GameState.upgrade_bonus(&"crash_damage"), 0.0, 1.0)
		GameState.crawler_hull = maxf(GameState.crawler_hull - (worst - impact_threshold) * impact_damage * soften, 0.0)
		GameFeel.shake(clampf(worst * 0.4, 2.0, 7.0))
		AudioManager.play_sfx(&"crash", 0.0)
		Freight.jolt()
		if CrawlerDamage.current_stage() >= CrawlerDamage.BATTERED:
			# A battered hull throws sparks and loose bits.
			Burst.spawn(Vector3(where.x, global_position.y + 0.8, where.z), Color(1.0, 0.8, 0.35), 10, 6.0, 0.08, 0.35)
			AudioManager.play_sfx(&"clank", -6.0)


## Fuel burned per metre right now, with the weather, the governor and upgrades.
func fuel_rate(ground_fuel: float = 1.0) -> float:
	var weather := 1.0
	var events := get_tree().get_first_node_in_group("road_events") as RoadEvents
	if events:
		weather = events.fuel_multiplier()
	weather = 1.0 + (weather - 1.0) * (1.0 - clampf(GameState.upgrade_bonus(&"storm_filter"), 0.0, 1.0))
	var governor := 0.8 if GameState.has_perk(&"governor") else 1.0
	var injectors := 1.0 - clampf(GameState.upgrade_bonus(&"fuel_use"), 0.0, 0.9)
	return fuel_per_meter * ground_fuel * weather * governor * injectors


func _burn_fuel(ground: Dictionary, distance: float, delta: float) -> void:
	if throttle > 0.01 and GameState.crawler_fuel > 0.0:
		var ground_fuel := float(ground.fuel)
		if terrain == &"shallows" and GameState.has_perk(&"charts"):
			ground_fuel = 1.25  # Nell's charts: the channels, not the open water
		GameState.crawler_fuel = maxf(GameState.crawler_fuel - distance * fuel_rate(ground_fuel), 0.0)
		if GameState.crawler_fuel <= 0.0:
			_use_reserve()
	if GameState.crawler_fuel >= GameState.crawler_max_fuel - 0.5 and GameState.is_flag_set(&"reserve_used"):
		GameState.set_flag(&"reserve_used", false)  # filled up: the reserve can is full again
	if float(ground.damage) > 0.0 and absf(forward_speed) > 3.0:
		var wear := 1.0 - clampf(GameState.upgrade_bonus(&"terrain_damage"), 0.0, 1.0)
		GameState.crawler_hull = maxf(GameState.crawler_hull - float(ground.damage) * wear * delta, 0.0)


## The reserve can (an upgrade): once per fill-up, when the tank runs dry.
func _use_reserve() -> void:
	var reserve := GameState.upgrade_bonus(&"reserve_fuel")
	if reserve <= 0.0 or GameState.is_flag_set(&"reserve_used"):
		return
	GameState.set_flag(&"reserve_used")
	GameState.crawler_fuel = minf(reserve, GameState.crawler_max_fuel)
	EventBus.toast.emit("Reserve can: +%d fuel" % roundi(reserve))
	AudioManager.play_sfx(&"heal")


func _field_repair(delta: float) -> void:
	var events := get_tree().get_first_node_in_group("road_events") as RoadEvents
	var under_fire := events != null and events.chase_active()  # no patching with raiders ramming
	if not GameState.in_crew(&"juno") or speed() > 0.3 or under_fire:
		_stopped_time = 0.0
		_repair_announced = false
		return
	_stopped_time += delta
	var limit := GameState.crawler_max_hull * minf(field_repair_limit + GameState.upgrade_bonus(&"field_repair"), 1.0)
	if _stopped_time >= field_repair_delay and GameState.crawler_hull < limit:
		if not _repair_announced:
			_repair_announced = true
			EventBus.toast.emit("Juno is patching the hull")
		GameState.crawler_hull = minf(GameState.crawler_hull + field_repair_rate * delta, limit)


## Set the tracks up now, behind the level's fade-in (see TreadMarks).
func _ready_treads() -> void:
	if not is_inside_tree() or get_parent() == null:
		return
	if _treads == null:
		_treads = TreadLayer.new(tread_color, tread_width, tread_spacing)
	_treads.marks = TreadMarks.for_level(get_parent(), tread_color)


## Sliding sideways, braking hard or handbraking at speed: what marks a road.
func is_skidding() -> bool:
	return absf(lateral_speed) > skid_slip \
			or (throttle < -0.5 and forward_speed > skid_brake_speed) \
			or (_handbrake and absf(forward_speed) > 3.0)


## Two tracks from the back wheels (TreadLayer), shaped by the ground. None on
## ground that takes no marks (water), in the air, or on a road unless skidding.
func _lay_tracks(ground: Dictionary) -> void:
	if _treads == null:
		_treads = TreadLayer.new(tread_color, tread_width, tread_spacing)
	var wheels: Array[Vector3] = []
	for wheel: Vector2 in TREAD_WHEELS:
		wheels.append(global_position + _right() * wheel.x - _forward() * wheel.y)
	var style := Terrain.track_style(ground)
	var rolling: bool = ground.get("marks", true) and is_on_floor() and (not style.skids_only or is_skidding())
	_treads.lay(get_parent(), wheels, rolling, style)


## The level's tread marks in the Crawler's colour, if any have been laid yet.
func tread_marks() -> TreadMarks:
	return _treads.marks if _treads and is_instance_valid(_treads.marks) else null


func _sample_terrain() -> StringName:
	return Terrain.sample_at(get_world_3d(), global_position)


func _update_focus() -> void:
	focused_interactable = null
	if speed() > interact_max_speed or Dialogue.is_active:
		return
	_reach_shape.radius = interact_reach
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = _reach_shape
	params.transform = Transform3D(Basis(), global_position + Vector3.UP)
	params.collision_mask = Layers.INTERACTABLE
	params.collide_with_areas = true
	params.collide_with_bodies = false
	var best := INF
	for result in get_world_3d().direct_space_state.intersect_shape(params, 8):
		var interactable := result.collider as Interactable
		if interactable and interactable.enabled:
			var distance := global_position.distance_squared_to(interactable.global_position)
			if distance < best:
				best = distance
				focused_interactable = interactable
	if focused_interactable == null and can_make_camp():
		focused_interactable = camp_spot


## After dark, stopped, and nothing else going on: you can make camp here.
func can_make_camp() -> bool:
	if not DayCycle.is_night() or speed() > 0.5 or is_hauled or Dialogue.is_active or SceneLoader.is_traveling:
		return false
	var events := get_tree().get_first_node_in_group("road_events") as RoadEvents
	return events == null or not events.chase_active()


func _animate(ground: Dictionary, delta: float) -> void:
	# Engine hum: pitch follows speed, volume follows throttle.
	var load := clampf(absf(throttle), 0.0, 1.0)
	_engine.pitch_scale = lerpf(_engine.pitch_scale, 0.7 + absf(forward_speed) / max_speed * 1.1 + load * 0.15, 1.0 - exp(-6.0 * delta))
	_engine.volume_db = lerpf(_engine.volume_db, -20.0 + load * 6.0, 1.0 - exp(-6.0 * delta))
	var hurt := CrawlerDamage.current_stage()
	if hurt >= CrawlerDamage.WRECKED:
		# A rough engine: the note wobbles, and now and then it coughs.
		_engine.pitch_scale = maxf(_engine.pitch_scale + sin(_time * 19.0) * 0.025 + randf_range(-0.015, 0.015), 0.3)
		_cough_timer -= delta
		if _cough_timer <= 0.0:
			_cough_timer = randf_range(1.2, 3.0)
			_engine.volume_db -= 10.0
	for wheel: Node3D in _wheels:
		wheel.rotation.x -= forward_speed / 0.45 * delta
	var lean := -steer * clampf(absf(forward_speed) / max_speed, 0.0, 1.0) * 0.08
	_body.rotation.z = lerpf(_body.rotation.z, lean, 1.0 - exp(-8.0 * delta))
	var bumpy := terrain == &"rubble" and absf(forward_speed) > 2.0
	_body.position.y = randf_range(0.0, 0.06) if bumpy else 0.0
	# Loose panels rattle at speed: the body shivers, and something clanks.
	var rattling := hurt >= CrawlerDamage.BATTERED and absf(forward_speed) > 3.0
	_body.position.x = randf_range(-0.025, 0.025) if rattling else 0.0
	_rattle_timer -= delta
	if rattling and _rattle_timer <= 0.0:
		_rattle_timer = randf_range(0.6, 1.6) if hurt >= CrawlerDamage.WRECKED else randf_range(1.5, 3.5)
		AudioManager.play_sfx(&"clank", -18.0, randf_range(0.7, 1.1))
	_rumble_timer -= delta
	if bumpy and _rumble_timer <= 0.0:
		_rumble_timer = 0.12
		GameFeel.rumble(0.18 * clampf(absf(forward_speed) / max_speed, 0.3, 1.0), 0.14)

	_update_headlights()
	var dust: Color = ground.dust
	_dust_timer -= delta
	if dust.a > 0.0 and absf(forward_speed) > 5.0 and _dust_timer <= 0.0:
		_dust_timer = 0.06
		_spawn_dust(dust)


## Two headlights by the lamps, lit by how dark it is (DayCycle).
func _build_headlights() -> void:
	for lamp_name in ["LampL", "LampR"]:
		var lamp := _body.get_node_or_null(lamp_name) as MeshInstance3D
		if lamp == null:
			continue
		_lamps.append(lamp)
		var light := SpotLight3D.new()
		light.name = "Headlight" + lamp_name.substr(4)
		# High and angled down: the toon shader only bands light that hits the
		# ground fairly square, so a low, flat beam would never show.
		light.position = Vector3(lamp.position.x * 0.8, 2.4, lamp.position.z + 0.2)
		light.rotation_degrees = Vector3(-38, 0, 0)
		light.light_color = Color(1.0, 0.9, 0.68)
		light.spot_range = headlight_range
		light.spot_angle = 30.0
		light.spot_attenuation = 0.0  # no 1/d falloff, just the range edge
		light.spot_angle_attenuation = 0.5
		light.shadow_enabled = false
		light.visible = false
		_body.add_child(light)
		_headlights.append(light)
	# The spotlight, shown once it's fitted.
	_spotlight_lamp = ToonMaterials.box(_body, Vector3(0.5, 0.32, 0.36), Vector3(0.5, 2.38, -1.25), Color(0.13, 0.12, 0.13))
	_spotlight_lamp.name = "SpotlightLamp"
	var glass := ToonMaterials.box(_spotlight_lamp, Vector3(0.4, 0.22, 0.04), Vector3(0, 0, -0.2), Color(1.0, 0.86, 0.4))
	_lamps.append(glass)
	_spotlight = SpotLight3D.new()
	_spotlight.name = "Spotlight"
	_spotlight.position = Vector3(0.0, 4.2, -1.0)
	_spotlight.rotation_degrees = Vector3(spotlight_pitch, 0, 0)
	_spotlight.light_color = Color(1.0, 0.94, 0.78)
	_spotlight.spot_range = spotlight_range
	_spotlight.spot_angle = 26.0
	_spotlight.spot_attenuation = 0.0
	_spotlight.spot_angle_attenuation = 0.3
	_spotlight.shadow_enabled = false
	_spotlight.visible = false
	_body.add_child(_spotlight)
	_update_headlights()


func headlights_on() -> bool:
	return not _headlights.is_empty() and _headlights[0].visible


## How far the lit lights reach (m): the headlights, or the spotlight once fitted.
func headlights_reach() -> float:
	var reach := 0.0
	for light: SpotLight3D in _headlights + [_spotlight]:
		if light and light.visible:
			reach = maxf(reach, light.spot_range)
	return reach


func _update_headlights() -> void:
	var dark := DayCycle.darkness()
	for light in _headlights:
		light.visible = dark > 0.05
		light.light_energy = 2.6 * dark
	# A wrecked hull's left headlight flickers on a loose wire.
	if not _headlights.is_empty() and CrawlerDamage.current_stage() >= CrawlerDamage.WRECKED and randf() < 0.15:
		_headlights[0].light_energy *= randf_range(0.05, 0.4)
	var fitted := GameState.has_perk(&"spotlight")
	if _spotlight:
		_spotlight_lamp.visible = fitted
		_spotlight.visible = fitted and dark > 0.05
		_spotlight.light_energy = 3.0 * dark
	for lamp in _lamps:
		lamp.set_instance_shader_parameter(&"tint", Color(1.0, 0.92, 0.65, dark * 0.9))


func _spawn_dust(color: Color) -> void:
	var level := get_parent()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(color.darkened(0.6 * DayCycle.darkness()), color.a)  # unshaded, so dim it at night
	var puff := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * randf_range(0.5, 0.9)
	puff.mesh = mesh
	puff.material_override = material
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puff.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	level.add_child(puff)
	var side := 1.0 if randf() < 0.5 else -1.0
	puff.global_position = global_position + _right() * side * 1.0 - _forward() * 1.8 + Vector3.UP * 0.3
	var tween := puff.create_tween().set_parallel()
	tween.tween_property(puff, "position:y", puff.position.y + 1.0, 0.6)
	tween.tween_property(puff, "scale", Vector3.ONE * 1.8, 0.6)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.6)
	tween.chain().tween_callback(puff.queue_free)


func _forward() -> Vector3:
	return Vector3(-sin(heading), 0.0, -cos(heading))


func _right() -> Vector3:
	return Vector3(cos(heading), 0.0, -sin(heading))

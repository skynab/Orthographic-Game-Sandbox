class_name Player
extends CharacterBody3D
## The on-foot player. Shared movement and combat helpers live here; behaviour
## lives in the states under StateMachine (Move, Dash, Aim, Melee, Heal, Hurt, Dead).
##
## Tick order each physics frame: poll the input buffer -> run the current
## state (sets horizontal velocity) -> gravity -> move_and_slide -> footprints.
## Walking leaves boot prints, left and right in turn; a dash leaves a scuff.
## Both fade like the Crawler's tracks (TreadMarks).

@export_group("Run")
@export var move_speed := 6.5
@export var acceleration := 70.0
## Used instead of `acceleration` when reversing direction, so turns feel snappy.
@export var turn_acceleration := 140.0
@export var friction := 80.0
@export var turn_speed := 22.0

@export_group("Camera")
## How far the camera leads ahead of the player while running / aiming.
@export var look_ahead_move := 1.2
@export var look_ahead_aim := 3.0

@export_group("Gun")
@export var projectile_scene: PackedScene
## Ammo is measured in shots; melee hits refill it.
@export var max_ammo := 4.0
@export var ammo_per_hit := 0.5
@export var shot_damage := 2
@export var shot_speed := 28.0
@export var shot_knockback := 5.0
@export var fire_cooldown := 0.25

@export_group("Healing")
@export var max_medkits := 3
@export var medkit_heal := 3

@export_group("Interaction")
## Radius around the player in which Interactables can be used.
@export var interact_reach := 1.0

@export_group("Footprints")
## Metres between prints (one foot, then the other).
@export var stride := 0.85
## A print's width and length (m).
@export var print_size := Vector2(0.22, 0.4)
## Seconds before a print has faded away.
@export var print_life := 15.0
## Each foot sits this far either side of the line you walk (m).
@export var foot_spacing := 0.13

@onready var visual: Node3D = $Visual
@onready var model: Humanoid = $Visual/Model
@onready var aim_line: Node3D = $AimLine
@onready var attack_pivot: Node3D = $AttackPivot
@onready var melee_hitbox: Hitbox = $AttackPivot/MeleeHitbox
@onready var slash: Node3D = $AttackPivot/Slash
@onready var health: HealthComponent = $HealthComponent
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var input_buffer: InputBuffer = $InputBuffer
@onready var state_machine: StateMachine = $StateMachine
@onready var dash_state: PlayerDashState = $StateMachine/Dash

## Read by PixelCamera to lead the view.
var camera_look_ahead := Vector3.ZERO
## True while dashing: hurtboxes ignore every hit.
var is_invulnerable := false
var _base_max_health := 5
## Flat unit vectors on the ground plane.
var facing := Vector3.FORWARD

var _prints: TreadMarks
var _scuffs: TreadMarks
var _print_from := Vector3.INF
## Where the last print was laid: prints point the way you walked since.
var _last_print := Vector3.INF
var _walked := 0.0
var _left_foot := false
var _dash_from: Variant = null
var aim_direction := Vector3.FORWARD

var ammo := 0.0
var medkits := 0
## input_buffer.time of the last empty-gun trigger pull (the HUD flashes on it).
var last_dry_fire := -INF
## The nearest usable Interactable in reach (only while in Move), else null.
var focused_interactable: Interactable

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _next_shot_time := 0.0
var _reach_shape := SphereShape3D.new()


func _ready() -> void:
	add_to_group("player")
	_base_max_health = health.max_health
	_apply_assist()
	Settings.changed.connect(_apply_assist)
	ToonMaterials.add_keep_warm(self)
	add_to_group("camera_target")
	add_to_group("spawn_target")
	add_to_group("interactor")
	aim_line.visible = false
	slash.visible = false
	if GameState.is_flag_set(&"spare_cell"):
		max_ammo += 1.0
	# Carry stats over from the last level (negative = start full).
	ammo = GameState.player_ammo if GameState.player_ammo >= 0.0 else max_ammo
	medkits = GameState.player_medkits if GameState.player_medkits >= 0 else max_medkits
	if GameState.player_health > 0:
		health.health = mini(GameState.player_health, health.max_health)
	hurtbox.hit.connect(_on_hit)
	health.died.connect(_on_died)
	EventBus.dialog_started.connect(_on_dialog_started)
	# Set the prints up now, behind the level's fade-in (see TreadMarks).
	_ready_marks.call_deferred()


func _physics_process(delta: float) -> void:
	input_buffer.poll(delta)
	_update_focus()
	state_machine.physics_update(delta)
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= _gravity * delta
	move_and_slide()
	_lay_prints()
	visual.scale = visual.scale.lerp(Vector3.ONE, 1.0 - exp(-12.0 * delta))
	# Blink during mercy invulnerability.
	var blinking := health.is_invulnerable() and not health.is_dead()
	visual.visible = not blinking or fmod(input_buffer.time, 0.12) < 0.07
	if not health.is_dead():
		GameState.player_health = health.health
		GameState.player_ammo = ammo
		GameState.player_medkits = medkits


## Boot prints every `stride` metres walked, left foot then right; a dash
## leaves one scuff along its path instead. A jump (arriving somewhere) lays
## nothing.
func _lay_prints() -> void:
	var level := get_parent()
	var here := global_position
	var moved := Vector3(here.x - _print_from.x, 0.0, here.z - _print_from.z)
	_print_from = here
	if level == null or moved.length() > 2.0:
		_walked = 0.0
		_dash_from = null
		_last_print = here
		return
	if state_machine.current_name() == &"Dash":
		if _dash_from == null and is_on_floor():
			_dash_from = here
		_walked = 0.0
		return
	if _dash_from != null:
		_scuff(level, _dash_from, here)
		_dash_from = null
		_last_print = here
	if not is_on_floor() or moved.length() < 0.001:
		return
	_walked += moved.length()
	if _walked < stride:
		return
	_walked -= stride
	_left_foot = not _left_foot
	# The way you walked over the stride, not this frame's wobble (sliding along a wall, turning).
	var since := Vector3(here.x - _last_print.x, 0.0, here.z - _last_print.z)
	var along := since.normalized() if since.length() > 0.2 and since.length() < stride * 3.0 else moved.normalized()
	_last_print = here
	var foot := here + Vector3.UP.cross(along) * foot_spacing * (-1.0 if _left_foot else 1.0)
	footprints().add_segment(foot - along * print_size.y * 0.5, foot + along * print_size.y * 0.5, print_size.x)


func _ready_marks() -> void:
	if is_inside_tree() and get_parent():
		footprints()
		_get_scuffs(get_parent())


## The level's boot prints.
func footprints() -> TreadMarks:
	if not is_instance_valid(_prints):
		_prints = TreadMarks.for_level(get_parent(), TreadMarks.FOOTPRINT_COLOR, print_life)
		_prints.pattern = TreadMarks.Pattern.BOOT
		_prints.lift = 0.03
	return _prints


## The level's dash scuffs, if any (for tests).
func scuffs() -> TreadMarks:
	return _scuffs if is_instance_valid(_scuffs) else null


func _scuff(level: Node, from: Vector3, to: Vector3) -> void:
	if Vector2(to.x - from.x, to.z - from.z).length() >= 0.6:
		_get_scuffs(level).add_segment(from, to, 0.34)


func _get_scuffs(level: Node) -> TreadMarks:
	if not is_instance_valid(_scuffs):
		_scuffs = TreadMarks.for_level(level, TreadMarks.SCUFF_COLOR, print_life * 0.7)
		_scuffs.lift = 0.03
	return _scuffs


## Which way the player faces, as a yaw (for saving).
func facing_yaw() -> float:
	return yaw_of(facing)


## Called by SceneLoader when arriving at a SpawnPoint: stand there facing its -Z.
func arrive_at(xform: Transform3D) -> void:
	global_position = xform.origin
	velocity = Vector3.ZERO
	face(-xform.basis.z, 0.0, true)
	reset_physics_interpolation()


func try_dash() -> bool:
	return dash_state.try_begin()


## Movement input as a world-space direction (length 0..1, keeps analog strength).
func get_move_input() -> Vector3:
	return screen_to_world(Input.get_vector("move_left", "move_right", "move_up", "move_down"))


## Accelerate horizontal velocity toward `direction * speed`.
func apply_movement(direction: Vector3, speed: float, delta: float) -> void:
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var target := direction * speed
	var rate := friction
	if direction != Vector3.ZERO:
		rate = turn_acceleration if horizontal.dot(target) < 0.0 else acceleration
	horizontal = horizontal.move_toward(target, rate * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z


## Turn the visual toward `direction` (ignored if near zero).
func face(direction: Vector3, delta: float, instant := false) -> void:
	direction.y = 0.0
	if direction.length_squared() < 0.0001:
		return
	facing = direction.normalized()
	var yaw := yaw_of(facing)
	if instant:
		visual.rotation.y = yaw
	else:
		visual.rotation.y = lerp_angle(visual.rotation.y, yaw, 1.0 - exp(-turn_speed * delta))


## Recompute aim_direction from the right stick or the mouse.
func update_aim_direction() -> Vector3:
	if InputMode.using_gamepad:
		var stick := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
		if stick.length() > 0.2:
			aim_direction = screen_to_world(stick).normalized()
		else:
			var move := get_move_input()
			aim_direction = move.normalized() if move.length() > 0.2 else facing
	else:
		var cam := get_viewport().get_camera_3d() as PixelCamera
		if cam:
			var hit: Variant = cam.root_to_ground(InputMode.mouse_position, global_position.y)
			if hit is Vector3:
				var to_hit: Vector3 = hit - global_position
				to_hit.y = 0.0
				if to_hit.length() > 0.1:
					aim_direction = to_hit.normalized()
	return aim_direction


## Where a melee swing goes: toward the mouse on keyboard, else the stick or facing.
func attack_direction() -> Vector3:
	if not InputMode.using_gamepad:
		return update_aim_direction()
	var move := get_move_input()
	return move.normalized() if move.length() > 0.2 else facing


func horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


# --- Combat -------------------------------------------------------------------

func add_ammo(amount: float) -> void:
	ammo = minf(ammo + amount, max_ammo)


## Fire one shot if there's ammo and the gun is ready. Returns true if it fired.
func try_fire(direction: Vector3) -> bool:
	if input_buffer.time < _next_shot_time:
		return false
	if ammo < 1.0:
		last_dry_fire = input_buffer.time
		AudioManager.play_sfx(&"dry_fire")
		return false
	ammo -= 1.0
	_next_shot_time = input_buffer.time + fire_cooldown
	face(direction, 0.0, true)
	var shot := projectile_scene.instantiate() as Projectile
	get_parent().add_child(shot)
	var origin := global_position + Vector3.UP * 0.9 + direction * 0.5
	var info := DamageInfo.create(shot_damage, direction * shot_knockback, self)
	shot.launch(origin, direction * shot_speed, info, Layers.WORLD | Layers.ENEMY_HURTBOX)
	visual.scale = Vector3(1.1, 0.95, 0.85)
	GameFeel.shake(1.0)
	AudioManager.play_sfx(&"shot", -2.0)
	return true


func can_heal() -> bool:
	return medkits > 0 and health.health < health.max_health and not health.is_dead()


func use_medkit() -> void:
	medkits -= 1
	health.heal(medkit_heal)
	GameFeel.flash(visual, Color(0.5, 1.0, 0.6, 0.7), 0.12)
	AudioManager.play_sfx(&"heal")


func add_medkit(count: int = 1) -> void:
	medkits = mini(medkits + count, max_medkits)


func _on_hit(info: DamageInfo) -> void:
	if health.is_dead():
		return
	# Transition first: leaving Heal clears the tint, which would eat the flash.
	state_machine.transition_to(&"Hurt", {"info": info})
	GameFeel.hitstop(0.08)
	GameFeel.shake(4.0)
	GameFeel.flash(visual, Color(1.0, 0.3, 0.3, 0.9), 0.08)
	AudioManager.play_sfx(&"hurt")


func _on_dialog_started(_id: StringName) -> void:
	if not health.is_dead():
		state_machine.transition_to(&"Talk")


func _update_focus() -> void:
	focused_interactable = null
	if state_machine.current_name() != &"Move":
		return
	_reach_shape.radius = interact_reach
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = _reach_shape
	params.transform = Transform3D(Basis(), global_position + Vector3.UP * 0.8)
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


func _on_died() -> void:
	GameFeel.hitstop(0.15)
	GameFeel.shake(6.0)
	AudioManager.play_sfx(&"player_down", 0.0, 1.0, 0.0)
	state_machine.transition_to(&"Dead")


## Screen-space stick/keys -> world direction on the ground plane.
func screen_to_world(input: Vector2) -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return Vector3(input.x, 0.0, input.y)
	var right := cam.global_transform.basis.x
	var forward := -cam.global_transform.basis.z
	right.y = 0.0
	forward.y = 0.0
	return right.normalized() * input.x - forward.normalized() * input.y


## Assist health: extra pips on top of the scene's max (current health keeps pace).
func _apply_assist() -> void:
	var new_max := Settings.player_max_health(_base_max_health)
	if new_max != health.max_health:
		var gained := new_max - health.max_health
		health.max_health = new_max
		health.health = clampi(health.health + maxi(gained, 0), 0, new_max) if health.health > 0 else health.health
		health.health_changed.emit(health.health, new_max)


static func yaw_of(direction: Vector3) -> float:
	return atan2(-direction.x, -direction.z)

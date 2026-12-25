class_name Enemy
extends CharacterBody3D
## Shared body for enemies: navigation, facing, line of sight, hit reactions and
## death. Behaviour lives in the StateMachine's states:
##   Spawn -> Chase -> Telegraph -> Attack -> Recover -> Chase ...
## with Stagger on hits and Dead at zero health. Each enemy type supplies its
## own Attack state and tunes the others in its scene.

signal defeated(enemy: Enemy)

@export_group("Movement")
@export var move_speed := 4.0
@export var acceleration := 30.0
@export var turn_speed := 10.0

@export_group("Senses")
## Start an attack when the target is this close and visible.
@export var attack_range := 3.0
## Back away if the target is closer than this (0 = never).
@export var retreat_range := 0.0
## Off for indirect fire (the mortar lobs shells over cover).
@export var needs_line_of_sight := true
## Height of the eyes for line-of-sight checks.
@export var eye_height := 0.9

## Start waiting in the Idle state (placed enemies) instead of rising out of
## the floor (spawned enemies).
@export var start_idle := false
## Shown on the HUD's boss bar when this enemy is in group "boss".
@export var display_name := ""
## Stands around without noticing the player (a crew loitering before a
## fight); clear it to let them hunt. Getting hit still sets them off.
@export var passive := false

@export_group("Guard")
## Hits from within this arc in front are blocked (0 = no shield). Heavy hits
## (combo finishers) break the guard instead; it's also down while recovering.
@export var guard_arc_degrees := 0.0
@export var guard_break_time := 1.6

@export_group("Reactions")
## Scales knockback from hits (heavier enemies: lower).
@export var knockback_scale := 1.0

@export_group("Footprints")
## Leaves prints as it walks (FootprintTrail; off for the big machines).
@export var leaves_prints := true
@export var print_stride := 0.8
## A print's width and length (m): boots, or a scrap rat's paws.
@export var print_size := Vector2(0.22, 0.4)
@export var print_spacing := 0.13

@onready var visual: Node3D = $Visual
@onready var health: HealthComponent = $HealthComponent
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var nav_agent: NavigationAgent3D = $NavigationAgent3D
@onready var state_machine: StateMachine = $StateMachine
@onready var telegraph: Node3D = $Telegraph

## The player, found by group.
var target: Node3D
## Hits still hurt but don't stagger (set by attack states).
var super_armor := false
## Hurtboxes ignore hits entirely while true (set while spawning).
var is_invulnerable := false
var facing := Vector3.FORWARD

## Whether the shield is up right now (only meaningful with a guard arc).
var guard_up := false

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _repath_timer := 0.0
var _clock := 0.0
var _guard_broken_until := 0.0
var _trail: FootprintTrail


func _ready() -> void:
	add_to_group("enemy")
	telegraph.visible = false
	# A placed enemy's turn becomes its facing. The visual and the telegraph turn
	# in the body's own space, so the body itself has to stay unrotated.
	if absf(rotation.y) > 0.001:
		var yaw := rotation.y
		rotation.y = 0.0
		facing = Vector3.FORWARD.rotated(Vector3.UP, yaw)
		visual.rotation.y = yaw
	if start_idle and state_machine.has_node("Idle"):
		# StateMachine enters its current state when this node is ready.
		state_machine.current = state_machine.get_node("Idle")
	hurtbox.hit.connect(_on_hit)
	health.died.connect(_on_died)
	if leaves_prints:
		_trail = FootprintTrail.new(print_stride, print_size, print_spacing)


func _physics_process(delta: float) -> void:
	_clock += delta
	if not is_instance_valid(target):
		target = get_tree().get_first_node_in_group("player") as Node3D
	state_machine.physics_update(delta)
	if guard_arc_degrees > 0.0:
		var state := state_machine.current_name()
		guard_up = _clock >= _guard_broken_until and state not in [&"Recover", &"Stagger", &"Dead"]
		var model := visual.get_node_or_null("Model")
		if model is Humanoid:
			model.guarding = guard_up
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= _gravity * delta
	move_and_slide()
	if _trail:
		_trail.step(SceneLoader.current_level, global_position, is_on_floor() and not health.is_dead())


## Prints this enemy has laid into (the level's shared ones), if any yet.
func footprints() -> TreadMarks:
	return _trail.prints if _trail and is_instance_valid(_trail.prints) else null


## Bosses sleep in a Dormant state until the level wakes them.
func wake() -> void:
	if state_machine.current_name() == &"Dormant":
		state_machine.transition_to(&"Intro")


func is_awake() -> bool:
	return not passive and state_machine.current_name() != &"Dormant"


func has_target() -> bool:
	if not is_instance_valid(target):
		return false
	var player := target as Player
	return player == null or not player.health.is_dead()


func flat_to_target() -> Vector3:
	var offset := target.global_position - global_position
	offset.y = 0.0
	return offset


func distance_to_target() -> float:
	return flat_to_target().length()


func direction_to_target() -> Vector3:
	return flat_to_target().normalized()


func has_line_of_sight() -> bool:
	var eye := global_position + Vector3.UP * eye_height
	var goal := target.global_position + Vector3.UP * eye_height
	var query := PhysicsRayQueryParameters3D.create(eye, goal, Layers.WORLD)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Path toward `point` on the navmesh (re-pathing a few times a second).
func navigate_toward(point: Vector3, speed: float, delta: float) -> void:
	_repath_timer -= delta
	if _repath_timer <= 0.0:
		nav_agent.target_position = point
		_repath_timer = 0.2
	var next := nav_agent.get_next_path_position()
	var direction := next - global_position
	direction.y = 0.0
	if direction.length() < 0.05:
		direction = point - global_position
		direction.y = 0.0
	steer(direction.normalized(), speed, delta)


func steer(direction: Vector3, speed: float, delta: float) -> void:
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	horizontal = horizontal.move_toward(direction * speed, acceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	face(direction, delta)


func brake(delta: float, rate: float = -1.0) -> void:
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	horizontal = horizontal.move_toward(Vector3.ZERO, (acceleration if rate < 0.0 else rate) * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z


## Turn toward `direction` (at turn_speed, or at once). `facing` is where the
## model actually points, so a slow turner (the brute's shield, a turret's
## guns) really is slow to come round.
func face(direction: Vector3, delta: float, instant := false) -> void:
	direction.y = 0.0
	if direction.length_squared() < 0.0001:
		return
	var yaw := Player.yaw_of(direction.normalized())
	if instant:
		visual.rotation.y = yaw
	else:
		visual.rotation.y = lerp_angle(visual.rotation.y, yaw, 1.0 - exp(-turn_speed * delta))
	facing = Vector3.FORWARD.rotated(Vector3.UP, visual.rotation.y)


## Show the ground marker for an attack in `direction`.
func show_telegraph(direction: Vector3, length: float, width: float) -> void:
	telegraph.visible = true
	telegraph.rotation.y = Player.yaw_of(direction)
	var strip := telegraph.get_child(0) as MeshInstance3D
	strip.material_override = Settings.warning_material()
	strip.scale = Vector3(width, 1.0, length)
	strip.position = Vector3(0.0, 0.0, -length / 2.0 - 0.3)


func hide_telegraph() -> void:
	telegraph.visible = false
	set_windup(0.0)


## Pose the model for an attack wind-up (0..1): the hound opens its jaw, the
## gunner raises its rifle.
func set_windup(amount: float) -> void:
	var model := visual.get_node_or_null("Model")
	if model is ScrapHound:
		model.jaw_open = amount
	elif model is Humanoid:
		model.aiming = amount > 0.0
	elif model is TurretModel:
		model.windup = amount


## Called by the Hurtbox before damage: true if the shield stops this hit.
func blocks_hit(info: DamageInfo) -> bool:
	if guard_arc_degrees <= 0.0 or not guard_up or not info.source is Node3D:
		return false
	var to_source := (info.source as Node3D).global_position - global_position
	to_source.y = 0.0
	if to_source.length() < 0.01 or rad_to_deg(facing.angle_to(to_source.normalized())) > guard_arc_degrees / 2.0:
		return false
	if info.heavy:
		_guard_broken_until = _clock + guard_break_time
		AudioManager.play_sfx_at(&"clank", global_position, 2.0, 0.7)
		GameFeel.shake(2.5)
		return false  # the finisher lands, and the guard drops
	AudioManager.play_sfx_at(&"clank", global_position)
	GameFeel.flash(visual, Color(1.0, 0.75, 0.35, 0.8), 0.05)
	var attacker := info.source as CharacterBody3D
	if attacker and attacker.is_in_group("player"):
		attacker.velocity += to_source.normalized() * 4.0
	return true


func _on_hit(info: DamageInfo) -> void:
	# Transition first: leaving Telegraph/Recover clears the tint, which would eat the flash.
	if not health.is_dead() and not super_armor:
		state_machine.transition_to(&"Stagger", {"info": info})
	GameFeel.flash(visual, Color(1, 1, 1, 1), 0.07)
	if not health.is_dead():
		AudioManager.play_sfx_at(&"enemy_hurt", global_position, -2.0)


func _on_died() -> void:
	state_machine.transition_to(&"Dead")
	defeated.emit(self)

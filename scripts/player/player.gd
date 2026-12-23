class_name Player
extends CharacterBody3D
## The on-foot player. Shared movement helpers live here; behaviour lives in
## the states under StateMachine (Move, Dash, Aim).
##
## Tick order each physics frame: poll the input buffer -> run the current
## state (sets horizontal velocity) -> gravity -> move_and_slide.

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

@onready var visual: Node3D = $Visual
@onready var body_mesh: MeshInstance3D = $Visual/Body
@onready var aim_line: Node3D = $AimLine
@onready var input_buffer: InputBuffer = $InputBuffer
@onready var state_machine: StateMachine = $StateMachine
@onready var dash_state: PlayerDashState = $StateMachine/Dash

## Read by PixelCamera to lead the view.
var camera_look_ahead := Vector3.ZERO
## True while dashing. Damage checks this from Phase 2.
var is_invulnerable := false
## Flat unit vectors on the ground plane.
var facing := Vector3.FORWARD
var aim_direction := Vector3.FORWARD

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _ready() -> void:
	add_to_group("player")
	add_to_group("camera_target")
	aim_line.visible = false


func _physics_process(delta: float) -> void:
	input_buffer.poll(delta)
	state_machine.physics_update(delta)
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= _gravity * delta
	move_and_slide()
	visual.scale = visual.scale.lerp(Vector3.ONE, 1.0 - exp(-12.0 * delta))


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


func horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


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


static func yaw_of(direction: Vector3) -> float:
	return atan2(-direction.x, -direction.z)

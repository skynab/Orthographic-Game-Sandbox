class_name PixelCamera
extends Camera3D
## Orthographic follow camera for the low-res pixel look.
##
## Moving an orthographic camera by fractions of a pixel makes edges "crawl".
## So the camera only ever moves in whole-pixel steps along its own screen axes,
## and the leftover fraction is reported in `pixel_offset` so PixelView can shift
## the upscaled image by that much. The world stays rock-steady while scrolling
## stays smooth. Keep the camera's rotation fixed: snapping relies on it.

## World units per low-res pixel is 1 / pixels_per_unit.
@export var pixels_per_unit := 24.0
## How quickly the camera catches up with its target (higher = tighter).
@export var follow_speed := 8.0
## How far back along its view axis the camera sits. Only affects clipping.
@export var distance := 40.0
## Toggle with the debug_toggle_snap action (F1) to compare shimmer.
@export var snap_enabled := true
## Followed node. If empty, the first node in group "camera_target" is used.
## If the target has a Vector3 `camera_look_ahead` property, the view leads by it.
@export var target: Node3D
## How quickly the look-ahead offset eases in and out (lower = lazier).
@export var look_ahead_speed := 3.5
## How fast screen shake dies away (higher = shorter).
@export var shake_decay := 14.0

## Sub-pixel remainder in low-res pixels (screen space, +y down).
var pixel_offset := Vector2.ZERO

var _focus := Vector3.ZERO
var _look_ahead := Vector3.ZERO
var _has_focus := false
var _shake := 0.0
var _default_pixels_per_unit := 0.0
var _default_follow_speed := 0.0


func _ready() -> void:
	add_to_group("pixel_camera")
	_default_pixels_per_unit = pixels_per_unit
	_default_follow_speed = follow_speed
	projection = PROJECTION_ORTHOGONAL
	# Positioned every rendered frame in _process, so it must not be interpolated.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	get_viewport().size_changed.connect(_update_size)
	EventBus.level_changed.connect(_on_level_changed)
	_update_size()


func _update_size() -> void:
	size = get_viewport().get_visible_rect().size.y / pixels_per_unit


func texel_size() -> float:
	return 1.0 / pixels_per_unit


## Kick the view by up to `pixels` low-res pixels (see GameFeel.shake).
func add_shake(pixels: float) -> void:
	_shake = maxf(_shake, pixels)


## A level can set `camera_pixels_per_unit` / `camera_follow_speed` on its root
## (the overworld zooms out to map scale); otherwise the defaults come back.
func _on_level_changed(level: Node) -> void:
	target = null
	_has_focus = false
	_shake = 0.0
	var ppu: Variant = level.get(&"camera_pixels_per_unit") if level else null
	pixels_per_unit = float(ppu) if ppu is float or ppu is int else _default_pixels_per_unit
	var follow: Variant = level.get(&"camera_follow_speed") if level else null
	follow_speed = float(follow) if follow is float or follow is int else _default_follow_speed
	_update_size()


## Root-viewport position (e.g. InputMode.mouse_position) -> the point on the
## horizontal plane at `height` under it, or null if the ray misses.
func root_to_ground(root_position: Vector2, height: float) -> Variant:
	var view := get_viewport().get_parent() as PixelView
	var local := view.root_to_viewport(root_position) if view else root_position
	return Plane(Vector3.UP, height).intersects_ray(project_ray_origin(local), project_ray_normal(local))


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("debug_toggle_snap"):
		snap_enabled = not snap_enabled

	# A target removed with its level may linger a frame before it's freed.
	if not is_instance_valid(target) or not target.is_inside_tree():
		target = get_tree().get_first_node_in_group("camera_target") as Node3D
	if is_instance_valid(target) and target.is_inside_tree():
		var goal := target.get_global_transform_interpolated().origin
		var wanted_look: Variant = target.get(&"camera_look_ahead")
		if not wanted_look is Vector3:
			wanted_look = Vector3.ZERO
		if _has_focus:
			_focus = _focus.lerp(goal, 1.0 - exp(-follow_speed * delta))
			_look_ahead = _look_ahead.lerp(wanted_look, 1.0 - exp(-look_ahead_speed * delta))
		else:
			_focus = goal
			_look_ahead = wanted_look
			_has_focus = true

	var cam_basis := global_transform.basis
	var ideal := _focus + _look_ahead + cam_basis.z * distance

	# Shake in whole pixels along the screen axes, so it stays crisp.
	if _shake > 0.05:
		var kick := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake
		ideal += (cam_basis.x * roundf(kick.x) + cam_basis.y * roundf(kick.y)) * texel_size()
		_shake *= exp(-shake_decay * delta)
	else:
		_shake = 0.0

	if not snap_enabled:
		global_position = ideal
		pixel_offset = Vector2.ZERO
		return

	# Snap in camera space, where x/y are the screen axes.
	var texel := texel_size()
	var local := cam_basis.inverse() * ideal
	var snapped_local := Vector3(
		roundf(local.x / texel) * texel,
		roundf(local.y / texel) * texel,
		local.z
	)
	global_position = cam_basis * snapped_local

	# The camera lags the ideal spot by `remainder` pixels, so the image must be
	# shifted the opposite way on screen (camera +y is screen up, hence the flip).
	var remainder := (local - snapped_local) / texel
	pixel_offset = Vector2(-remainder.x, remainder.y)

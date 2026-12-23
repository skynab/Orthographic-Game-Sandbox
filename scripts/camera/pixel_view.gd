class_name PixelView
extends SubViewportContainer
## Shows the low-res 3D world, upscaled with nearest filtering.
##
## The SubViewport is rendered `margin` pixels larger than the base resolution
## on every side, so the image can be shifted by PixelCamera's sub-pixel
## remainder without showing an empty edge. Must process after the camera
## (see process_priority in main.tscn) or the shift lags a frame and jitters.

@export var margin := 1

@onready var sub_viewport: SubViewport = $SubViewport
@onready var camera: PixelCamera = $SubViewport/PixelCamera

var _base_size := Vector2i.ZERO


func _ready() -> void:
	stretch = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_base_size = Vector2i(
		ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height")
	)
	sub_viewport.size = _base_size + Vector2i.ONE * margin * 2
	size = sub_viewport.size


func _process(_delta: float) -> void:
	var offset := Vector2(-margin, -margin) + camera.pixel_offset
	# Round to whole window pixels so every low-res pixel stays the same width.
	var scale_factor := _window_scale()
	position = (offset * scale_factor).round() / scale_factor


## Root-viewport (640x360 canvas) coordinates -> pixel coordinates in the
## SubViewport, accounting for the margin and the sub-pixel shift.
func root_to_viewport(root_position: Vector2) -> Vector2:
	return root_position - global_position


func _window_scale() -> float:
	var window_size := Vector2(get_tree().root.size)
	var ratio := window_size / Vector2(_base_size)
	return maxf(1.0, floorf(minf(ratio.x, ratio.y)))

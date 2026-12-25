class_name FootprintTrail
extends RefCounted
## Prints for something on foot: one every `stride` metres walked, left and
## right in turn (`spacing` either side of the line walked), each pointing the
## way it walked over that stride, so sliding along a wall doesn't twist them.
## A jump (arriving somewhere) lays nothing. The courier and enemies share the
## level's prints (TreadMarks.FOOTPRINT_COLOR, boot-shaped); `size` sets how
## big a print is (a boot, or a scrap rat's paw).

var stride: float
var size: Vector2
var spacing: float
var life: float
## The prints it lays into (the level's shared ones; made on first use).
var prints: TreadMarks

var _from := Vector3.INF
var _last := Vector3.INF
var _walked := 0.0
var _left := false


func _init(print_stride: float = 0.85, print_size: Vector2 = Vector2(0.22, 0.4), foot_spacing: float = 0.13, print_life: float = 15.0) -> void:
	stride = print_stride
	size = print_size
	spacing = foot_spacing
	life = print_life


## The level's prints, made now (behind the level's fade-in) if need be.
func ready_prints(level: Node) -> TreadMarks:
	if not is_instance_valid(prints) and level:
		prints = TreadMarks.for_level(level, TreadMarks.FOOTPRINT_COLOR, life)
		prints.pattern = TreadMarks.Pattern.BOOT
		prints.lift = 0.03
	return prints


## Call every physics frame. Not `walking` (in the air, dashing, dead) lays
## nothing and starts the next stride afresh from here.
func step(level: Node, here: Vector3, walking: bool) -> void:
	var moved := Vector3(here.x - _from.x, 0.0, here.z - _from.z)
	_from = here
	if level == null or moved.length() > 2.0 or not walking:
		_walked = 0.0
		_last = here
		return
	_walked += moved.length()
	if _walked < stride:
		return
	_walked -= stride
	_left = not _left
	var since := Vector3(here.x - _last.x, 0.0, here.z - _last.z)
	_last = here
	var along := since.normalized() if since.length() > 0.2 and since.length() < stride * 3.0 else moved.normalized()
	if along.is_zero_approx():
		return
	var foot := here + Vector3.UP.cross(along) * spacing * (-1.0 if _left else 1.0)
	ready_prints(level).add_segment(foot - along * size.y * 0.5, foot + along * size.y * 0.5, size.x)

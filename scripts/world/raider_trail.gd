class_name RaiderTrail
extends Node3D
## Tracks a Wrecker buggy left across the overworld (Tobin's job, "Fresh
## Tracks"): two pale tracks along `points`, smoothed into curves with a little
## wander, as a buggy's back wheels would leave them. Unlike driven tracks they
## don't fade. Shown while `flag` is set; drawn the first time it is.
## Points are in this node's space (keep it at the origin, unturned).

@export var flag := &"trail_active"
@export var points := PackedVector3Array()
## Between the left and right tracks (a Wrecker buggy's wheels: 1.56 m).
@export var gauge := 1.56
## A loaded buggy's tyres sink in wider than an empty one's.
@export var tread_width := 0.3
@export var spacing := 0.6
## How far the tracks wander off the smoothed line, side to side (m).
@export var wander := 0.5
@export var color := TreadMarks.RAIDER_COLOR

var marks: TreadMarks


func _ready() -> void:
	EventBus.flag_changed.connect(func(_flag: StringName, _value: Variant) -> void: _refresh())
	_refresh()


func _refresh() -> void:
	var shown := GameState.is_flag_set(flag)
	if shown and marks == null:
		_lay()
	if marks:
		marks.visible = shown


## The smoothed line through `points` (Catmull-Rom), as a dense polyline.
func path() -> PackedVector3Array:
	var out := PackedVector3Array()
	if points.size() < 2:
		return points
	for i in points.size() - 1:
		var p0 := points[maxi(i - 1, 0)]
		var p1 := points[i]
		var p2 := points[i + 1]
		var p3 := points[mini(i + 2, points.size() - 1)]
		var steps := maxi(ceili(p1.distance_to(p2) / 0.5), 1)
		for s in steps:
			var t := float(s) / steps
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 \
					+ (3.0 * p1 - p0 - 3.0 * p2 + p3) * t3))
	out.append(points[points.size() - 1])
	return out


## Length of the trail along its smoothed line (m).
func length() -> float:
	var line := path()
	var total := 0.0
	for i in line.size() - 1:
		total += line[i].distance_to(line[i + 1])
	return total


func _lay() -> void:
	marks = TreadMarks.new()
	marks.name = "Marks"
	marks.color = color
	marks.lifetime = 1e9  # they don't fade
	marks.capacity = 1024
	marks.always_shown = true  # the job needs it, whatever the Options say
	add_child(marks)
	var line := path()
	var travelled := 0.0
	var next_at := 0.0
	var last_left: Variant = null
	var last_right: Variant = null
	for i in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		var step := a.distance_to(b)
		while next_at <= travelled + step and step > 0.0:
			var center := a.lerp(b, (next_at - travelled) / step)
			var along := Vector3(b.x - a.x, 0.0, b.z - a.z).normalized()
			var across := Vector3.UP.cross(along)
			center += across * wander * sin(next_at * 0.21) * cos(next_at * 0.083)
			var left := center - across * gauge * 0.5
			var right := center + across * gauge * 0.5
			if last_left != null:
				marks.add_segment(last_left, left, tread_width)
				marks.add_segment(last_right, right, tread_width)
			last_left = left
			last_right = right
			next_at += spacing
		travelled += step

class_name TreadLayer
extends RefCounted
## Lays a vehicle's tracks as its wheels roll: each wheel lays a strip every
## `spacing` metres, joined end to end into a track, in the level's shared
## TreadMarks of `color`, shaped by the ground (Terrain.track_style()). Not
## rolling (in the air, on water, not skidding on a road) breaks the tracks,
## and so does a jump (arriving somewhere, the winch): no strip across it.

var color: Color
var width: float
var spacing: float
## The marks it lays into (made on first use).
var marks: TreadMarks

var _last: Array = []


func _init(track_color: Color, track_width: float = 0.4, track_spacing: float = 0.5) -> void:
	color = track_color
	width = track_width
	spacing = track_spacing


## Call every physics frame with each wheel's ground point (global) and the
## ground's track style.
func lay(level: Node, wheels: Array[Vector3], rolling: bool, style: Dictionary = Terrain.TRACK_DEFAULTS) -> void:
	if _last.size() != wheels.size():
		_last.resize(wheels.size())
		_last.fill(null)
	for i in wheels.size():
		if not rolling:
			_last[i] = null
			continue
		var at := wheels[i]
		var last: Variant = _last[i]
		if last == null or at.distance_to(last) > spacing * 6.0:
			_last[i] = at
		elif at.distance_to(last) >= spacing:
			if not is_instance_valid(marks):
				marks = TreadMarks.for_level(level, color)
			if float(style.gaps) <= 0.0 or randf() >= float(style.gaps):
				marks.add_segment(last, at, width * float(style.width), float(style.strength), float(style.life))
			_last[i] = at

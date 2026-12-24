class_name Terrain
## How each ground type changes the Crawler's driving. Multipliers apply to the
## Crawler's exported values; `damage` is hull lost per second while moving;
## `dust` is the colour of the dust it kicks up (alpha 0 = none).

const DEFAULT := &"dirt"

const PARAMS := {
	&"road": {"name": "Road", "speed": 1.0, "accel": 1.0, "drag": 1.0, "grip": 1.0, "fuel": 1.0,
		"damage": 0.0, "dust": Color(0, 0, 0, 0)},
	&"dirt": {"name": "Dirt", "speed": 0.72, "accel": 0.8, "drag": 1.4, "grip": 0.85, "fuel": 1.25,
		"damage": 0.0, "dust": Color(0.62, 0.5, 0.36, 0.7)},
	&"sand": {"name": "Sand", "speed": 0.42, "accel": 0.55, "drag": 3.0, "grip": 0.6, "fuel": 2.0,
		"damage": 0.0, "dust": Color(0.92, 0.82, 0.58, 0.7)},
	&"rubble": {"name": "Rubble", "speed": 0.55, "accel": 0.6, "drag": 2.0, "grip": 0.8, "fuel": 1.5,
		"damage": 4.0, "dust": Color(0.56, 0.54, 0.52, 0.7)},
	# The Drowned Reach: flooded streets. Slow and thirsty, but harmless.
	&"shallows": {"name": "Shallows", "speed": 0.5, "accel": 0.6, "drag": 2.6, "grip": 0.7, "fuel": 2.2,
		"damage": 0.0, "dust": Color(0.72, 0.86, 0.9, 0.7)},
	&"mud": {"name": "Mud", "speed": 0.66, "accel": 0.7, "drag": 1.8, "grip": 0.75, "fuel": 1.4,
		"damage": 0.0, "dust": Color(0.4, 0.34, 0.26, 0.7)},
}


static func get_params(id: StringName) -> Dictionary:
	return PARAMS.get(id, PARAMS[DEFAULT])

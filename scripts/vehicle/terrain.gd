class_name Terrain
## How each ground type changes the Crawler's driving. Multipliers apply to the
## Crawler's exported values; `damage` is hull lost per second while moving;
## `dust` is the colour of the dust it kicks up (alpha 0 = none); `marks` false
## means the Crawler leaves no tread marks there (TreadMarks). `tracks` shapes
## the marks it does leave (see track_style()).

const DEFAULT := &"dirt"

const PARAMS := {
	# Tyres don't mark tarmac: only skids and hard braking leave rubber.
	&"road": {"name": "Road", "speed": 1.0, "accel": 1.0, "drag": 1.0, "grip": 1.0, "fuel": 1.0,
		"damage": 0.0, "dust": Color(0, 0, 0, 0),
		"tracks": {"width": 0.85, "strength": 0.9, "life": 0.6, "skids_only": true}},
	# The Dustway's open ground: grass over packed dirt.
	&"dirt": {"name": "Grass", "speed": 0.72, "accel": 0.8, "drag": 1.4, "grip": 0.85, "fuel": 1.25,
		"damage": 0.0, "dust": Color(0.5, 0.6, 0.36, 0.7)},
	# Loose sand: wide, soft ruts that blow over fast.
	&"sand": {"name": "Sand", "speed": 0.42, "accel": 0.55, "drag": 3.0, "grip": 0.6, "fuel": 2.0,
		"damage": 0.0, "dust": Color(0.92, 0.82, 0.58, 0.7),
		"tracks": {"width": 1.5, "strength": 0.75, "life": 0.5}},
	# Broken ground: the tyres only touch down here and there.
	&"rubble": {"name": "Rubble", "speed": 0.55, "accel": 0.6, "drag": 2.0, "grip": 0.8, "fuel": 1.5,
		"damage": 4.0, "dust": Color(0.56, 0.54, 0.52, 0.7),
		"tracks": {"strength": 0.8, "gaps": 0.4}},
	# The Drowned Reach: flooded streets. Slow and thirsty, but harmless.
	&"shallows": {"name": "Shallows", "speed": 0.5, "accel": 0.6, "drag": 2.6, "grip": 0.7, "fuel": 2.2,
		"damage": 0.0, "dust": Color(0.72, 0.86, 0.9, 0.7), "marks": false},
	# The Ashway's ash fields: soft, thirsty, grey dust; tracks sink deep and stay.
	&"ash": {"name": "Ash", "speed": 0.5, "accel": 0.6, "drag": 2.4, "grip": 0.7, "fuel": 1.8,
		"damage": 0.0, "dust": Color(0.62, 0.62, 0.64, 0.75),
		"tracks": {"width": 1.4, "life": 2.5}},
	# Mud holds deep, wide tracks for a long time.
	&"mud": {"name": "Mud", "speed": 0.66, "accel": 0.7, "drag": 1.8, "grip": 0.75, "fuel": 1.4,
		"damage": 0.0, "dust": Color(0.4, 0.34, 0.26, 0.7),
		"tracks": {"width": 1.25, "life": 2.0}},
}

## How tread marks look on a ground with no `tracks` entry (and what each
## entry's keys default to): `width` and `strength` scale the strips, `life`
## how long they last; `skids_only` marks only skids and hard braking; `gaps`
## is the share of strips left out (patchy tracks).
const TRACK_DEFAULTS := {"width": 1.0, "strength": 1.0, "life": 1.0, "skids_only": false, "gaps": 0.0}


static func get_params(id: StringName) -> Dictionary:
	return PARAMS.get(id, PARAMS[DEFAULT])


## The tread-mark style on a ground (its get_params()), every key filled in.
static func track_style(ground: Dictionary) -> Dictionary:
	var style := TRACK_DEFAULTS.duplicate()
	style.merge(ground.get("tracks", {}), true)
	return style


## The ground type at `position`: the highest-priority TerrainZone there, or
## DEFAULT outside every zone.
static func sample_at(world: World3D, position: Vector3) -> StringName:
	var query := PhysicsPointQueryParameters3D.new()
	query.position = position + Vector3.UP * 0.5
	query.collision_mask = Layers.TERRAIN
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var best := DEFAULT
	var best_priority := -INF
	for result in world.direct_space_state.intersect_point(query, 8):
		var zone := result.collider as TerrainZone
		if zone and zone.zone_priority > best_priority:
			best_priority = zone.zone_priority
			best = zone.terrain
	return best

class_name FastTravel
## Fast travel between stops on the current overworld map: from the Crawler,
## to any stop you've stopped at (or driven away from) before. It costs the
## fuel the drive would (straight-line distance, a fifth more for the roads'
## bends, at the Crawler's road fuel rate with upgrades and perks), and skips
## the road events on the way.

const ROAD_FACTOR := 1.2
## Stops closer than this to the Crawler aren't offered (you're there).
const HERE := 16.0


## Why you can't fast travel right now, or "" if you can.
static func blocked_reason(tree: SceneTree) -> String:
	var crawler := tree.get_first_node_in_group("crawler") as Crawler
	if crawler == null:
		return "Get back in the Crawler to travel."
	if Dialogue.is_active or SceneLoader.is_traveling:
		return "Not right now."
	if destinations(tree).is_empty():
		return "Stop somewhere first: any stop you've visited on this map shows up here."
	return ""


## [{stop: PointOfInterest, name, spawn, distance, fuel}], nearest first.
static func destinations(tree: SceneTree) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var crawler := tree.get_first_node_in_group("crawler") as Crawler
	if crawler == null:
		return out
	for node in tree.get_nodes_in_group("poi"):
		var stop := node as PointOfInterest
		if stop == null or stop.exit_spawn.is_empty() or not stop.is_visited():
			continue
		var distance := Vector2(stop.global_position.x - crawler.global_position.x, stop.global_position.z - crawler.global_position.z).length()
		if distance < HERE:
			continue
		out.append({"stop": stop, "name": stop.display_name, "spawn": stop.exit_spawn,
				"distance": distance, "fuel": fuel_cost(crawler, distance)})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.distance < b.distance)
	return out


static func fuel_cost(crawler: Crawler, distance: float) -> float:
	return distance * ROAD_FACTOR * crawler.fuel_rate(1.0)


## Drive to a destination from destinations(). False if there's not enough fuel.
static func go(destination: Dictionary) -> bool:
	if GameState.crawler_fuel < float(destination.fuel):
		return false
	GameState.crawler_fuel -= float(destination.fuel)
	DayCycle.advance(float(destination.distance) * ROAD_FACTOR)
	EventBus.toast.emit("Drove to %s (-%d fuel)" % [destination.name, ceili(float(destination.fuel))])
	SceneLoader.travel(SceneLoader.current_level.scene_file_path, String(destination.spawn))
	return true

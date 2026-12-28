class_name RoadChase
extends Node
## A road chase: the roof-gun answer to an ambush. RoadEvents starts one when
## the ambush conversation picks "Man the roof gun". Raider buggies pour out
## from behind the Crawler and try to run it down while you drive and shoot.
## It ends when:
## - every raider is wrecked ("won"): their stash, plus a bounty a buggy
## - you outrun the rest, all far behind for a few seconds ("lost"): the bounty
##   for any you wrecked, no stash
## - the hull gives out ("stripped"): they take some scrap and go
## - it runs too long ("timeout"): the rest break off, bounty only
## With Sable aboard and her sights fitted, she takes a shot every few seconds.

signal finished(outcome: String)

const DIALOGUE := "res://data/dialogue/road.dlg"
const STASH := 25
const BOUNTY := 5
const HULL_TOLL := 15
const LOSE_DISTANCE := 55.0
const LOSE_TIME := 3.0
const TIME_LIMIT := 90.0
const SABLE_INTERVAL := 3.5
const SABLE_RANGE := 26.0

@export var raider_count := 3
## Whose buggies: "wrecker" (raiders) or "depot" (Ashway patrols). Picks the
## buggies' paint and the chase's lines ("chase_*" or "patrol_*").
var livery := "wrecker"

var raiders: Array[Raider] = []
var wrecked := 0
## "" while running, then "won", "lost", "stripped" or "timeout".
var outcome := ""
var crawler: Crawler

var _time := 0.0
var _lost_time := 0.0
var _sable_timer := SABLE_INTERVAL
var _sable_spoke := false


func start(on: Crawler) -> void:
	crawler = on
	if crawler.roof_gun and crawler.roof_gun.level() > 0:
		crawler.roof_gun.active = true
	for i in raider_count:
		var raider := Raider.new()
		raider.target = crawler
		raider.side = 1.0 if i % 2 == 0 else -1.0
		raider.heading = crawler.heading
		raider.flank_distance = 5.0 + 2.5 * floorf(i / 2.0)
		raider.wrecked.connect(_on_wrecked)
		raider.livery = livery
		get_parent().add_child(raider)
		raider.global_position = _spawn_point(i)
		raider.speed = maxf(crawler.speed(), 12.0)
		raiders.append(raider)
	var key := Settings.label(&"vehicle_fire", InputMode.using_gamepad)
	var who := "Depot patrol!" if livery == "depot" else "Raiders!"
	EventBus.toast.emit("%s [%s] Roof gun" % [who, key] if crawler.roof_gun and crawler.roof_gun.level() > 0 else "%s Outrun them" % who)
	AudioManager.play_sfx(&"wave_start", -4.0)
	Dialogue.play_ambient(DIALOGUE, _section("start"))


## The road.dlg section for `moment` ("start", "won", "stripped") by livery.
func _section(moment: String) -> String:
	return ("patrol_" if livery == "depot" else "chase_") + moment


func is_running() -> bool:
	return outcome == ""


func remaining() -> int:
	var count := 0
	for raider in raiders:
		if is_instance_valid(raider) and not raider.is_wrecked:
			count += 1
	return count


func _physics_process(delta: float) -> void:
	if not is_running():
		return
	if crawler == null or not is_instance_valid(crawler):
		_finish("lost")
		return
	_time += delta
	if remaining() == 0:
		_finish("won")
		return
	if GameState.crawler_hull <= 0.0:
		_finish("stripped")
		return
	if _time >= TIME_LIMIT:
		_finish("timeout")
		return
	if _all_far_behind():
		_lost_time += delta
		if _lost_time >= LOSE_TIME:
			_finish("lost")
			return
	else:
		_lost_time = 0.0
	_sable_cover(delta)


func _all_far_behind() -> bool:
	for raider in raiders:
		if is_instance_valid(raider) and not raider.is_wrecked \
				and raider.global_position.distance_to(crawler.global_position) < LOSE_DISTANCE:
			return false
	return true


func _sable_cover(delta: float) -> void:
	if not GameState.in_crew(&"sable") or GameState.upgrade_level(&"sable_perch") <= 0:
		return
	_sable_timer -= delta
	if _sable_timer > 0.0:
		return
	_sable_timer = SABLE_INTERVAL
	var best: Raider = null
	var best_distance := SABLE_RANGE
	for raider in raiders:
		if is_instance_valid(raider) and not raider.is_wrecked:
			var distance := raider.global_position.distance_to(crawler.global_position)
			if distance < best_distance:
				best = raider
				best_distance = distance
	if best == null:
		return
	AudioManager.play_sfx(&"shot", -8.0, 0.8)
	best.take_hit(2)
	if not _sable_spoke:
		_sable_spoke = true
		Dialogue.play_ambient(DIALOGUE, "chase_sable")


func _on_wrecked(_raider: Raider) -> void:
	wrecked += 1
	if remaining() > 0:
		EventBus.toast.emit("Raider down: %d left" % remaining())


func _finish(result: String) -> void:
	outcome = result
	if crawler and is_instance_valid(crawler) and crawler.roof_gun:
		crawler.roof_gun.active = false
	for raider in raiders:
		if is_instance_valid(raider):
			raider.break_off()
	var bounty := wrecked * BOUNTY
	match result:
		"won":
			GameState.give_found_scrap(STASH + bounty)
			EventBus.toast.emit("Raiders broken: their stash and %d bounties" % wrecked)
			AudioManager.play_sfx(&"wave_clear")
			Dialogue.play_ambient(DIALOGUE, _section("won"))
		"stripped":
			var toll := mini(HULL_TOLL, GameState.scrap)
			GameState.scrap -= toll
			GameState.give_found_scrap(bounty)
			EventBus.toast.emit("They strip %d scrap and leave you limping" % toll)
			Dialogue.play_ambient(DIALOGUE, _section("stripped"))
		_:
			if bounty > 0:
				GameState.give_found_scrap(bounty)
			EventBus.toast.emit("Lost them" if result == "lost" else ("The patrol breaks off" if livery == "depot" else "The raiders break off"))
	finished.emit(result)
	queue_free()


## Behind the Crawler and spread across its track, on open ground it can
## drive straight from (not past the map's edge or behind a cliff).
func _spawn_point(index: int) -> Vector3:
	var back := Vector3(sin(crawler.heading), 0.0, cos(crawler.heading))
	var right := Vector3(cos(crawler.heading), 0.0, -sin(crawler.heading))
	var lanes := [0.0, -9.0, 9.0, -16.0, 16.0]
	var lane: float = lanes[index % lanes.size()]
	for attempt in 6:
		var distance := 28.0 - attempt * 3.0
		var spread := lane * (1.0 + attempt * 0.25) * (1.0 if attempt % 2 == 0 else -1.0)
		var point := crawler.global_position + back * distance + right * spread
		var ground: Variant = _ground_at(point)
		if ground is Vector3 and _is_clear(ground) and _in_sight(ground):
			return ground
	# Nowhere behind: try the flanks and ahead, nearer in.
	for angle in [PI * 0.5, -PI * 0.5, PI * 0.25, -PI * 0.25, PI]:
		var around := back.rotated(Vector3.UP, angle + index * 0.3)
		var ground: Variant = _ground_at(crawler.global_position + around * 18.0)
		if ground is Vector3 and _is_clear(ground) and _in_sight(ground):
			return ground
	return crawler.global_position + back * 6.0 + right * lane * 0.5


func _ground_at(point: Vector3) -> Variant:
	var space := crawler.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 20.0, point + Vector3.DOWN * 20.0, Layers.WORLD)
	var hit := space.intersect_ray(query)
	if hit.is_empty() or hit.normal.y < 0.8:
		return null
	return hit.position


func _in_sight(ground: Vector3) -> bool:
	var from := crawler.global_position + Vector3.UP * 1.0
	var query := PhysicsRayQueryParameters3D.create(from, ground + Vector3.UP * 1.0, Layers.WORLD)
	return crawler.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _is_clear(ground: Vector3) -> bool:
	var params := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.4, 1.0, 3.2)
	params.shape = box
	params.transform = Transform3D(Basis(), ground + Vector3.UP * 1.1)
	params.collision_mask = Layers.WORLD
	return crawler.get_world_3d().direct_space_state.intersect_shape(params, 1).is_empty()

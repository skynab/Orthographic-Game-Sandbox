class_name RoadEvents
extends Node
## Random things that happen on the road. Every few hundred metres of driving
## (`interval`, with some randomness) it rolls an event from road.dlg and plays
## it as a conversation with the Crawler stopped:
## - the hitchhiker (Sable) comes first, until she's picked up
## - then a random pick of: an ambush (ram through, or get out and fight),
##   a stranded trader, or a dust storm (fog and heavier fuel use for a while);
##   at night, ambushes come more often
## The people in an event stand by the road while it plays (Roadside).
## An ambush fight travels to the ambush zone and returns here afterwards. With
## the roof gun fitted, an ambush can be a road chase instead (RoadChase); no
## other event rolls while one runs.

## A dust storm's fog (DayCycle darkens it at night).
const STORM_FOG := Color(0.78, 0.66, 0.5)

@export_file("*.dlg") var dialogue_file := "res://data/dialogue/road.dlg"
@export var interval := Vector2(260.0, 420.0)
@export_file("*.tscn") var ambush_scene := "res://scenes/world/zones/ambush.tscn"
@export var storm_time := 25.0
@export var environment: WorldEnvironment
## The perk that ends ambushes on this map (the Dustway: Rook's Cut cleared).
@export var ambush_perk := &"open_road"
## Raider buggies in a road chase.
@export var chase_raiders := 3
## The event that comes up where an ambush would: "ambush" (Wreckers), or
## "checkpoint" on the Ashway (a Depot barrier across the highway).
@export var ambush_event := "ambush"
## Whose buggies chase you here: "wrecker", or "depot" on the Ashway.
@export var chase_livery := "wrecker"

## Metres left until the next event.
var distance_left := 0.0
var storm_left := 0.0
## The road chase under way, if any.
var chase: RoadChase
## Who's by the road for the event playing now (Roadside), if anyone.
var roadside: Roadside

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("road_events")
	# Our own copy, so a storm's fog can't linger in the shared scene resource.
	if environment and environment.environment:
		environment.environment = environment.environment.duplicate()
	_rng.randomize()
	distance_left = _rng.randf_range(interval.x, interval.y)
	EventBus.dialog_ended.connect(_on_dialog_ended)


func _physics_process(delta: float) -> void:
	var crawler := get_tree().get_first_node_in_group("crawler") as Crawler
	if crawler == null:
		return
	if storm_left > 0.0:
		storm_left -= delta
		if storm_left <= 0.0:
			_set_fog(0.0)
	if Dialogue.is_active or SceneLoader.is_traveling or crawler.speed() < 6.0 or chase_active():
		return
	distance_left -= crawler.speed() * delta
	if distance_left <= 0.0:
		distance_left = _rng.randf_range(interval.x, interval.y)
		trigger(_pick())


## Start a road event now (also handy for testing): "hitchhiker", "ambush",
## "checkpoint", "trader" or "storm".
func trigger(event: String) -> void:
	var crawler := get_tree().get_first_node_in_group("crawler") as Node3D
	if event == "storm":
		storm_left = storm_time
		_set_fog(0.022)
		Dialogue.play_ambient(dialogue_file, "event_storm")
		return
	_stage(event, crawler as Crawler)
	Dialogue.start(dialogue_file, "event_" + event, crawler)


## Put the event's people by the road. One scene at a time: the last one goes.
func _stage(event: String, crawler: Crawler) -> void:
	if roadside and is_instance_valid(roadside):
		roadside.queue_free()
	roadside = Roadside.stage(event, crawler)
	if roadside:
		get_parent().add_child(roadside)


## Start a road chase behind the Crawler now.
func start_chase() -> RoadChase:
	var crawler := get_tree().get_first_node_in_group("crawler") as Crawler
	if crawler == null or chase_active():
		return chase
	chase = RoadChase.new()
	chase.raider_count = chase_raiders
	chase.livery = chase_livery
	add_child(chase)
	chase.start(crawler)
	return chase


func chase_active() -> bool:
	return chase != null and is_instance_valid(chase) and chase.is_running()


func storm_active() -> bool:
	return storm_left > 0.0


## While a storm blows, the Crawler burns this much more fuel.
func fuel_multiplier() -> float:
	return 1.5 if storm_left > 0.0 else 1.0


func _pick() -> String:
	if not GameState.in_crew(&"sable") and not GameState.is_flag_set(&"sable_gone"):
		return "hitchhiker"
	var pool := [ambush_event, ambush_event, "trader", "storm"]
	if DayCycle.is_night() and ambush_event == "ambush":
		pool.append("ambush")  # raiders like the dark
	if GameState.has_perk(ambush_perk):
		pool = ["trader", "storm", "trader"]
	return pool[_rng.randi() % pool.size()]


func _on_dialog_ended(_id: StringName) -> void:
	if GameState.is_flag_set(&"chase_pending"):
		GameState.set_flag(&"chase_pending", false)
		start_chase()
		return
	if GameState.is_flag_set(&"ambush_pending"):
		GameState.set_flag(&"ambush_pending", false)
		var crawler := get_tree().get_first_node_in_group("crawler") as Crawler
		if crawler:
			SceneLoader.return_point = Transform3D(Basis(Vector3.UP, crawler.heading), crawler.global_position)
			SceneLoader.return_scene = SceneLoader.current_level.scene_file_path
		SceneLoader.travel(ambush_scene, "arrival")


func _set_fog(density: float) -> void:
	if environment == null or environment.environment == null:
		return
	var env := environment.environment
	env.fog_enabled = true
	env.fog_light_color = STORM_FOG.lerp(DayCycle.NIGHT_FOG, DayCycle.darkness())
	var tween := create_tween()
	tween.tween_property(env, "fog_density", density, 3.0)

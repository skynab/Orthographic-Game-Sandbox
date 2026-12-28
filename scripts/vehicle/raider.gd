class_name Raider
extends CharacterBody3D
## A Wrecker raider buggy in a road chase (RoadChase). It catches up to the
## Crawler, runs alongside on one flank, then flashes its lamp and swerves in
## to ram; after a ram (or a miss) it drops back and lines up again, sometimes
## on the other side. Roof-gun bolts wear its plating down (`health`).
## Caught by the Crawler's nose at speed it takes a beating, and the ram plow
## wrecks it outright. When the chase ends, any left break off and leave.
## Its back wheels leave pale tracks (TreadMarks.RAIDER_COLOR); on a road,
## only when it swerves in to ram.

signal wrecked(raider: Raider)

enum Mode { CATCH_UP, FLANK, WIND_UP, SWERVE, RECOVER, FLEE }

@export var max_speed := 25.0
@export var acceleration := 14.0
@export var turn_rate := 3.2
@export var health := 5
## Hull taken by a ram (less with the plow's crash damage cut).
@export var ram_damage := 6.0
@export var flank_distance := 5.5
@export var flank_time := Vector2(2.0, 3.4)
@export var wind_up_time := 0.5
@export var swerve_time := 1.1
@export var recover_time := 1.6

const RUST := Color(0.6, 0.3, 0.18)
const DARK := Color(0.13, 0.12, 0.13)
const STEEL := Color(0.45, 0.44, 0.46)
const LAMP_IDLE := Color(0.5, 0.42, 0.25)
const LAMP_LIT := Color(1.0, 0.85, 0.35)
## Paint by livery: [body, frame, flag]. "wrecker" (rust, a red rag) or "depot"
## (Depot patrols on the Ashway: grey, a blue pennant).
const LIVERIES := {
	"wrecker": [RUST, DARK, Color(0.8, 0.2, 0.16)],
	"depot": [Color(0.56, 0.58, 0.6), Color(0.16, 0.18, 0.22), Color(0.24, 0.42, 0.72)],
}
## The back wheels (local x, z), where its tracks start.
const TREAD_WHEELS := [Vector2(-0.78, 0.75), Vector2(0.78, 0.75)]

var mode := Mode.CATCH_UP
## Which flank it runs on: 1 = the Crawler's right, -1 = its left.
var side := 1.0
var heading := 0.0
var speed := 0.0
var target: Crawler
var is_wrecked := false
## Whose buggy: a key of LIVERIES (set before it's added).
var livery := "wrecker"

var _timer := 0.0
var _contact_cooldown := 0.0
var _stuck_time := 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _visual: Node3D
var _wheels: Array[Node3D] = []
var _lamp: MeshInstance3D
var _treads := TreadLayer.new(TreadMarks.RAIDER_COLOR, 0.3, 0.5)


func _ready() -> void:
	add_to_group("raider")
	collision_layer = Layers.ENEMY
	collision_mask = Layers.WORLD
	floor_snap_length = 0.5
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.5, 0.9, 2.3)
	shape.shape = box
	shape.position = Vector3(0, 0.6, 0)
	add_child(shape)
	_build_model()
	rotation.y = heading
	# Set its tracks up as it spawns (behind the Crawler), not on its first mark.
	(func() -> void:
		if is_inside_tree() and get_parent():
			_treads.marks = TreadMarks.for_level(get_parent(), TreadMarks.RAIDER_COLOR)).call_deferred()


## Wear its plating down by `amount`. True if that wrecked it.
func take_hit(amount: int) -> bool:
	if is_wrecked:
		return false
	health -= amount
	GameFeel.flash(_visual, Color.WHITE, 0.08)
	Burst.spawn(global_position + Vector3.UP * 1.0, Color(1.0, 0.78, 0.3), 5, 5.0, 0.1, 0.3)
	AudioManager.play_sfx_at(&"enemy_hurt", global_position, -4.0, 1.2)
	if health <= 0:
		_wreck()
		return true
	return false


## The chase is over: turn away and leave.
func break_off() -> void:
	if is_wrecked:
		return
	mode = Mode.FLEE
	_timer = 4.0
	_set_lamp(false)


func _physics_process(delta: float) -> void:
	if is_wrecked:
		return
	_contact_cooldown -= delta
	_timer -= delta
	if target == null or not is_instance_valid(target):
		break_off()
	var goal := _goal()
	var want_speed := _goal_speed(goal)

	# Turn toward the goal: quicker when slow, like the Crawler.
	var to_goal := goal - global_position
	to_goal.y = 0.0
	if to_goal.length() > 0.5:
		var want_heading := atan2(-to_goal.x, -to_goal.z)
		var turn := turn_rate * (1.6 if speed < 8.0 else 1.0) * delta
		heading = rotate_toward(heading, want_heading, turn)
	rotation.y = heading
	speed = move_toward(speed, want_speed, acceleration * delta)

	var forward := Vector3(-sin(heading), 0.0, -cos(heading))
	velocity.x = forward.x * speed
	velocity.z = forward.z * speed
	velocity.y = 0.0 if is_on_floor() else velocity.y - _gravity * delta
	var before := global_position
	move_and_slide()
	_check_stuck(global_position.distance_to(before), delta)
	_check_contact()
	_advance_mode()
	_animate(delta)
	_lay_tracks()


func _lay_tracks() -> void:
	var wheels: Array[Vector3] = []
	for wheel: Vector2 in TREAD_WHEELS:
		wheels.append(to_global(Vector3(wheel.x, 0.0, wheel.y)))
	var ground := Terrain.get_params(Terrain.sample_at(get_world_3d(), global_position))
	var style := Terrain.track_style(ground)
	var rolling: bool = ground.get("marks", true) and is_on_floor() and (not style.skids_only or mode == Mode.SWERVE)
	_treads.lay(get_parent(), wheels, rolling, style)


func _goal() -> Vector3:
	if target == null or not is_instance_valid(target):
		return global_position + Vector3(-sin(heading), 0.0, -cos(heading)) * 20.0
	var crawler_forward := Vector3(-sin(target.heading), 0.0, -cos(target.heading))
	var crawler_right := Vector3(cos(target.heading), 0.0, -sin(target.heading))
	match mode:
		Mode.SWERVE:
			return target.global_position + crawler_forward * 1.0
		Mode.RECOVER:
			return target.global_position + crawler_right * side * flank_distance * 1.8 - crawler_forward * 10.0
		Mode.FLEE:
			return global_position + (global_position - target.global_position).normalized() * 30.0
	return target.global_position + crawler_right * side * flank_distance - crawler_forward * 0.5


func _goal_speed(goal: Vector3) -> float:
	var pace := target.speed() if target and is_instance_valid(target) else 0.0
	var gap := global_position.distance_to(goal)
	match mode:
		Mode.SWERVE:
			return max_speed + 4.0
		Mode.RECOVER:
			return pace * 0.6
		Mode.FLEE:
			return max_speed
	# Close the gap to the flank point, then hold the Crawler's pace.
	return clampf(pace + clampf((gap - 1.0) * 1.6, -8.0, 12.0), 0.0, max_speed)


func _advance_mode() -> void:
	match mode:
		Mode.CATCH_UP:
			if global_position.distance_to(_goal()) < 3.0:
				mode = Mode.FLANK
				_timer = randf_range(flank_time.x, flank_time.y)
		Mode.FLANK:
			if _timer <= 0.0:
				mode = Mode.WIND_UP
				_timer = wind_up_time * Settings.windup_scale()
				_set_lamp(true)
				AudioManager.play_sfx_at(&"telegraph", global_position, -8.0, 1.3)
		Mode.WIND_UP:
			if _timer <= 0.0:
				mode = Mode.SWERVE
				_timer = swerve_time
				AudioManager.play_sfx_at(&"lunge", global_position, -6.0, 1.4)
		Mode.SWERVE:
			if _timer <= 0.0:
				_recover()
		Mode.RECOVER:
			if _timer <= 0.0:
				mode = Mode.CATCH_UP
		Mode.FLEE:
			if _timer <= 0.0:
				queue_free()


func _recover() -> void:
	mode = Mode.RECOVER
	_timer = recover_time
	_set_lamp(false)
	if randf() < 0.4:
		side = -side


## Touching the Crawler: its nose at speed hurts us; our swerve hurts it.
func _check_contact() -> void:
	if _contact_cooldown > 0.0 or target == null or not is_instance_valid(target) or mode == Mode.FLEE:
		return
	var offset := global_position - target.global_position
	offset.y = 0.0
	if offset.length() > 2.7:
		return
	_contact_cooldown = 0.6
	var crawler_forward := Vector3(-sin(target.heading), 0.0, -cos(target.heading))
	var away := offset.normalized() if offset.length() > 0.01 else -crawler_forward
	if away.dot(crawler_forward) > 0.6 and target.forward_speed > 10.0:
		# Run down by the Crawler's nose.
		speed *= 0.2
		global_position += away * 1.2
		GameFeel.shake(4.0)
		AudioManager.play_sfx_at(&"crash", global_position, -2.0, 1.2)
		var plow := GameState.upgrade_bonus(&"ram_free") > 0.0
		take_hit(99 if plow else 2)
		if not plow:
			_damage_crawler(ram_damage * 0.5)
		if not is_wrecked:
			_recover()
		return
	if mode == Mode.SWERVE:
		_damage_crawler(ram_damage)
		Freight.jolt()
		target.velocity += -away * 5.0
		GameFeel.shake(4.0)
		AudioManager.play_sfx_at(&"crash", global_position, 0.0)
	speed *= 0.5
	global_position += away * 0.6
	_recover()


func _damage_crawler(amount: float) -> void:
	var soften := 1.0 - clampf(GameState.upgrade_bonus(&"crash_damage"), 0.0, 1.0)
	GameState.crawler_hull = maxf(GameState.crawler_hull - amount * soften, 0.0)


## Wedged on a rock: back off at an angle and try again.
func _check_stuck(moved: float, delta: float) -> void:
	if speed > 6.0 and moved < speed * delta * 0.25:
		_stuck_time += delta
	else:
		_stuck_time = 0.0
	if _stuck_time > 0.8:
		_stuck_time = 0.0
		heading += PI * 0.6 * side
		speed = 4.0
		if mode == Mode.SWERVE or mode == Mode.WIND_UP:
			_recover()


func _wreck() -> void:
	is_wrecked = true
	collision_layer = 0
	remove_from_group("raider")
	var at := global_position + Vector3.UP * 0.7
	Burst.spawn(at, _paint(0), 10, 7.0, 0.16, 0.7)
	Burst.spawn(at, _paint(1), 6, 5.0, 0.2, 0.7)
	Burst.spawn(at, Color(1.0, 0.6, 0.25), 6, 6.0, 0.12, 0.3, 6.0)
	AudioManager.play_sfx_at(&"enemy_die", global_position, 0.0, 0.8)
	GameFeel.shake(3.0)
	wrecked.emit(self)
	# The burnt-out chassis tumbles to a stop, then goes.
	var tween := create_tween()
	tween.tween_property(_visual, "rotation", Vector3(0.4, 1.8, 2.6), 0.5)
	tween.parallel().tween_property(_visual, "position:y", 0.2, 0.5)
	tween.tween_interval(0.8)
	tween.tween_property(_visual, "scale", Vector3.ONE * 0.01, 0.3)
	tween.tween_callback(queue_free)


func _set_lamp(lit: bool) -> void:
	if _lamp:
		_lamp.set_instance_shader_parameter(&"tint", Color(LAMP_LIT, 0.9) if lit else Color(0, 0, 0, 0))


func _animate(delta: float) -> void:
	for wheel in _wheels:
		wheel.rotation.x -= speed / 0.38 * delta
	# Wind-up tell: the lamp flickers and the buggy leans toward the Crawler.
	if mode == Mode.WIND_UP:
		_set_lamp(fmod(_timer, 0.16) < 0.08)
	elif DayCycle.darkness() > 0.05 and _lamp:
		# At night the lamp glows dimly, so raiders can be seen coming.
		_lamp.set_instance_shader_parameter(&"tint", Color(LAMP_LIT, 0.5 * DayCycle.darkness()))
	var lean := -0.12 * side if mode == Mode.WIND_UP or mode == Mode.SWERVE else 0.0
	_visual.rotation.z = lerpf(_visual.rotation.z, lean, 1.0 - exp(-8.0 * delta))


func _paint(part: int) -> Color:
	return LIVERIES.get(livery, LIVERIES["wrecker"])[part]


func _build_model() -> void:
	_visual = ToonMaterials.pivot(self, Vector3.ZERO, "Visual")
	ToonMaterials.box(_visual, Vector3(1.4, 0.32, 2.2), Vector3(0, 0.55, 0), _paint(0))
	ToonMaterials.box(_visual, Vector3(1.2, 0.26, 0.9), Vector3(0, 0.82, 0.55), _paint(0).darkened(0.25))
	# Spiked ram bar on the nose.
	ToonMaterials.box(_visual, Vector3(1.5, 0.22, 0.24), Vector3(0, 0.5, -1.22), STEEL)
	for x in [-0.5, 0.0, 0.5]:
		ToonMaterials.box(_visual, Vector3(0.12, 0.12, 0.3), Vector3(x, 0.5, -1.45), STEEL.lightened(0.2))
	# Roll cage.
	for x in [-0.55, 0.55]:
		ToonMaterials.box(_visual, Vector3(0.08, 0.7, 0.08), Vector3(x, 1.05, -0.1), _paint(1))
	ToonMaterials.box(_visual, Vector3(1.18, 0.08, 0.08), Vector3(0, 1.4, -0.1), _paint(1))
	# Driver.
	ToonMaterials.box(_visual, Vector3(0.42, 0.42, 0.36), Vector3(0, 0.98, 0.15), Color(0.32, 0.27, 0.22))
	ToonMaterials.box(_visual, Vector3(0.28, 0.26, 0.28), Vector3(0, 1.3, 0.12), Color(0.2, 0.18, 0.17))
	# A red rag on a whip pole, so they read from above.
	ToonMaterials.box(_visual, Vector3(0.05, 1.3, 0.05), Vector3(-0.55, 1.3, 0.95), _paint(1))
	ToonMaterials.box(_visual, Vector3(0.04, 0.3, 0.45), Vector3(-0.55, 1.8, 1.15), _paint(2))
	for x in [-0.78, 0.78]:
		for z in [-0.75, 0.75]:
			var wheel := ToonMaterials.pivot(_visual, Vector3(x, 0.38, z))
			var tire := ToonMaterials.cylinder(wheel, 0.38, 0.3, Vector3.ZERO, _paint(1), 8)
			tire.rotation_degrees = Vector3(0, 0, 90)
			_wheels.append(wheel)
	_lamp = ToonMaterials.box(_visual, Vector3(0.5, 0.16, 0.1), Vector3(0, 0.78, -1.08), LAMP_IDLE)

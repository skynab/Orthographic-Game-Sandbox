class_name SearchlightPost
extends Node3D
## A Depot searchlight on a mast beside the Ashway highway (milestone 3 of
## docs/REGION_ASHWAY.md). By day it's dark. At night its beam sweeps back and
## forth along the road, and a Crawler caught in the pool of light is spotted:
## a Depot patrol gives chase (RoadEvents.start_chase), and the post rests a
## while before it can spot you again. Turn the post (rotation.y) so the
## lamp faces the road; it builds its own mast, lamp, light and beam.

@export var height := 6.0
## How steeply the lamp points down; with `height` this sets how far out the
## pool of light lands (6 m up at -34 degrees: about 9 m).
@export var pitch_degrees := -34.0
## How far the lamp swings either way, and how fast.
@export var sweep_degrees := 42.0
@export var sweep_speed := 0.55
## How close to the middle of the pool the Crawler has to be to be seen.
@export var catch_radius := 3.2
## Seconds after spotting you before it can again.
@export var rest_time := 120.0

## Times it's spotted the Crawler (for tests).
var spotted_count := 0

var _head: Node3D
var _light: SpotLight3D
var _beam: MeshInstance3D
var _clock := 0.0
var _rest := 0.0
var _phase := 0.0


func _ready() -> void:
	add_to_group("searchlight")
	_phase = fposmod(global_position.x * 0.37 + global_position.z * 0.11, TAU)
	var steel := Color(0.42, 0.43, 0.46)
	ToonMaterials.box(self, Vector3(0.3, height, 0.3), Vector3(0, height * 0.5, 0), steel)
	ToonMaterials.box(self, Vector3(1.0, 0.15, 1.0), Vector3(0, height - 0.1, 0), steel.darkened(0.3))
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, height, 0.5)
	shape.shape = box
	shape.position = Vector3(0, height * 0.5, 0)
	body.add_child(shape)
	add_child(body)
	_head = ToonMaterials.pivot(self, Vector3(0, height + 0.3, 0), "Head")
	var lamp := ToonMaterials.pivot(_head, Vector3.ZERO, "Lamp")
	lamp.rotation_degrees.x = pitch_degrees
	ToonMaterials.box(lamp, Vector3(0.7, 0.5, 0.8), Vector3(0, 0, 0.1), Color(0.16, 0.18, 0.22))
	var glass := ToonMaterials.box(lamp, Vector3(0.55, 0.38, 0.05), Vector3(0, 0, -0.32), Color(1.0, 0.95, 0.75))
	glass.name = "Glass"
	_light = SpotLight3D.new()
	_light.name = "Light"
	_light.light_color = Color(1.0, 0.96, 0.82)
	_light.spot_range = 18.0
	_light.spot_angle = 14.0
	_light.spot_attenuation = 0.0  # no 1/d falloff, or the toon bands never light
	_light.spot_angle_attenuation = 0.2
	_light.shadow_enabled = false
	lamp.add_child(_light)
	# A faint cone of light in the air, so you can see the beam coming.
	var length := height / sin(deg_to_rad(-pitch_degrees))
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.2
	mesh.bottom_radius = length * tan(deg_to_rad(_light.spot_angle))
	mesh.height = length
	mesh.radial_segments = 10
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color(1.0, 0.96, 0.8, 0.1)
	_beam = MeshInstance3D.new()
	_beam.name = "Beam"
	_beam.mesh = mesh
	_beam.material_override = material
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.position = Vector3(0, 0, -length * 0.5)
	_beam.rotation_degrees = Vector3(90, 0, 0)  # narrow end at the lamp
	lamp.add_child(_beam)
	_update(0.0)


func _process(delta: float) -> void:
	_clock += delta
	_update(delta)


func _update(_delta: float) -> void:
	var on := is_lit()
	_light.visible = on
	_beam.visible = on
	_light.light_energy = 3.2 * DayCycle.darkness()
	_head.rotation.y = deg_to_rad(sweep_degrees) * sin(_clock * sweep_speed + _phase)


## Lit after dark.
func is_lit() -> bool:
	return DayCycle.darkness() > 0.5


## Where the middle of the beam meets the ground now.
func beam_point() -> Vector3:
	var origin := _light.global_position
	var direction := -_light.global_transform.basis.z
	if direction.y > -0.05:
		return origin
	return origin + direction * ((origin.y - global_position.y) / -direction.y)


## Caught in the light: the patrol comes.
func spot(crawler: Crawler) -> void:
	_rest = rest_time
	spotted_count += 1
	EventBus.toast.emit("Spotted by a Depot searchlight!")
	AudioManager.play_sfx_at(&"telegraph", global_position, -2.0, 0.7)
	var events := get_tree().get_first_node_in_group("road_events") as RoadEvents
	if events and crawler:
		events.start_chase()


func _physics_process(delta: float) -> void:
	_rest -= delta
	if not is_lit() or _rest > 0.0 or Dialogue.is_active or SceneLoader.is_traveling:
		return
	var crawler := get_tree().get_first_node_in_group("crawler") as Crawler
	var events := get_tree().get_first_node_in_group("road_events") as RoadEvents
	if crawler == null or crawler.is_hauled or (events and events.chase_active()):
		return
	var pool := beam_point()
	if Vector2(crawler.global_position.x - pool.x, crawler.global_position.z - pool.z).length() < catch_radius:
		spot(crawler)

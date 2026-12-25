class_name WinchCrossing
extends Node3D
## A cable strung across the river between two posts: a shortcut for a Crawler
## with the winch upgrade. Stop at either post's landing and use it, and the
## Crawler hauls itself across to the other bank. Without the winch the post
## just says what it's for. Not while raiders are chasing you.
##
## The crossing runs along this node's local X: the landings are `half_span`
## either side of it. It builds its own posts, cable and Interactables.

@export var display_name := "Winch crossing"
@export var half_span := 11.0
## Metres per second while hauling.
@export var haul_speed := 5.5

var hauling := false
var landings: Array[Interactable] = []

var _cable_material: StandardMaterial3D


func _ready() -> void:
	add_to_group("winch_crossing")
	_build()


## World position of a landing: side -1 is local -X, +1 is local +X.
func landing(side: int) -> Vector3:
	return global_transform * Vector3(half_span * side, 0.0, 0.0)


func can_haul() -> bool:
	return GameState.upgrade_level(&"winch") > 0


func _process(_delta: float) -> void:
	var prompt := "Winch across" if can_haul() else "Winch post (needs a winch)"
	for spot in landings:
		spot.prompt = prompt
		spot.enabled = not hauling


func _on_used(by: Node, side: int) -> void:
	var crawler := by as Crawler
	if crawler == null or hauling:
		return
	if not can_haul():
		EventBus.toast.emit("A cable post. Juno could rig a winch for this.")
		return
	var events := get_tree().get_first_node_in_group("road_events") as RoadEvents
	if events and events.chase_active():
		EventBus.toast.emit("No time to rig the winch with raiders on your tail")
		return
	haul(crawler, side)


## Haul `crawler` from landing `side` to the other bank.
func haul(crawler: Crawler, side: int) -> void:
	hauling = true
	var start := landing(side)
	var finish := landing(-side)
	var across := (finish - start).normalized()
	crawler.begin_haul()
	crawler.heading = Player.yaw_of(across)
	crawler.rotation.y = crawler.heading
	AudioManager.play_sfx_at(&"rumble", crawler.global_position, -6.0, 1.4)
	GameFeel.rumble(0.3, 0.3)
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(crawler, "global_position", Vector3(start.x, crawler.global_position.y, start.z), 0.4)
	tween.tween_property(crawler, "global_position", Vector3(finish.x, crawler.global_position.y, finish.z),
			start.distance_to(finish) / haul_speed).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var splashes := create_tween().set_loops(int(start.distance_to(finish) / haul_speed / 0.35))
	splashes.tween_interval(0.35)
	splashes.tween_callback(func() -> void:
		Burst.spawn(crawler.global_position + Vector3.UP * 0.3, Color(0.7, 0.8, 0.9), 4, 3.0, 0.1, 0.4))
	await tween.finished
	splashes.kill()
	crawler.end_haul()
	hauling = false
	EventBus.toast.emit("Winched across")


func _build() -> void:
	var wood := Color(0.36, 0.27, 0.2)
	var steel := Color(0.3, 0.3, 0.33)
	for side in [-1, 1]:
		# The post stands beside the landing, a little off the crossing line.
		var post := ToonMaterials.pivot(self, Vector3(half_span * side * 0.8, 0.0, -2.6))
		ToonMaterials.box(post, Vector3(0.5, 3.2, 0.5), Vector3(0, 1.6, 0), wood)
		ToonMaterials.box(post, Vector3(1.1, 0.3, 0.3), Vector3(0, 3.0, 0), wood.darkened(0.2))
		ToonMaterials.cylinder(post, 0.35, 0.7, Vector3(0, 0.6, 0.45), steel, 8).rotation_degrees = Vector3(0, 0, 90)
		ToonMaterials.box(post, Vector3(0.9, 0.12, 0.9), Vector3(0, 0.06, 0), Color(0.9, 0.55, 0.2))
		var body := StaticBody3D.new()
		body.collision_layer = Layers.WORLD
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.6, 3.2, 0.6)
		shape.shape = box
		shape.position = Vector3(0, 1.6, 0)
		body.add_child(shape)
		post.add_child(body)
		var spot := Interactable.new()
		spot.name = "Landing%s" % ("West" if side < 0 else "East")
		spot.prompt_height = 3.0
		var reach := CollisionShape3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = 2.5
		reach.shape = sphere
		reach.position = Vector3(0, 1.0, 0)
		spot.add_child(reach)
		add_child(spot)
		spot.position = Vector3(half_span * side, 0.0, 0.0)
		spot.interacted.connect(_on_used.bind(side))
		landings.append(spot)
	# The cable, post top to post top.
	_cable_material = StandardMaterial3D.new()
	_cable_material.albedo_color = Color(0.12, 0.12, 0.14)
	var cable := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(half_span * 1.6, 0.08, 0.08)
	cable.mesh = mesh
	cable.material_override = _cable_material
	cable.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cable.position = Vector3(0, 3.0, -2.6)
	add_child(cable)

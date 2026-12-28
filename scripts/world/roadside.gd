class_name Roadside
extends Node3D
## Who and what a road event puts by the road, so its conversation has
## somebody to look at. RoadEvents stages one when an event fires, beside where
## the Crawler will coast to a stop:
## - "hitchhiker": Sable, thumb out. If she joins she walks to the Crawler and
##   climbs aboard; if not she stays by the road.
## - "trader": Hollis on an upturned crate by his cart, a wheel off its broken
##   axle. Help him and the wheel goes back on.
## - "ambush": chains across the road ahead between two posts, a barricade of
##   car doors and three scrappers behind it. Floor it and the scrappers dive
##   clear; the chains snap when the Crawler drives through.
## - "checkpoint" (the Ashway): a striped Depot barrier across the highway, a
##   guard hut and two guards. Pay (or bluff) and the barrier lifts. Drive
##   through it down and it snaps: that costs hull (nothing with the ram plow)
##   and a Depot patrol gives chase.
## Nothing here collides, so it never blocks the road. It all fades out once
## the Crawler is LEAVE_DISTANCE away.

const LEAVE_DISTANCE := 45.0
## How far to the side of the stopping point people stand.
const SIDE_OFFSET := 5.0
## How far ahead of the stopping point an ambush strings its chains.
const CHAIN_AHEAD := 9.0
const CHAIN_HALF_WIDTH := 5.0
const SCRAPPER_COAT := Color(0.74, 0.6, 0.28)
const SCRAPPER_HOOD := Color(0.36, 0.3, 0.2)
const DEPOT_COAT := Color(0.56, 0.58, 0.6)
const DEPOT_CAP := Color(0.2, 0.24, 0.32)
## The checkpoint's barrier: how far it reaches across the road from its post.
const BOOM_HALF_WIDTH := 4.2

var kind := ""
var crawler: Crawler
## The people in the scene (Humanoid models), for tests.
var people: Array[Humanoid] = []
var chains_snapped := false
var leaving := false
## The checkpoint's barrier: lifted (paid or bluffed), or broken (driven through).
var boom_up := false
var boom_broken := false

var _chains: Node3D
var _boom: Node3D
var _guards: Array[Humanoid] = []
var _cart_wheel: Node3D
var _scrappers: Array[Humanoid] = []
var _fading := false
var _hollis_before := 0


## Build the scene for `event` by `crawler`'s stopping point, or return null
## for events with nobody to show (the storm).
static func stage(event: String, by: Crawler) -> Roadside:
	if by == null or event not in ["hitchhiker", "trader", "ambush", "checkpoint"]:
		return null
	var scene := Roadside.new()
	scene.kind = event
	scene.crawler = by
	scene.name = "Roadside_" + event
	return scene


## Where a Crawler moving at its current speed comes to rest with no throttle.
static func stopping_point(by: Crawler) -> Vector3:
	var forward := Vector3(-sin(by.heading), 0.0, -cos(by.heading))
	var speed := maxf(by.forward_speed, 0.0)
	return by.global_position + forward * (speed * speed / (2.0 * by.brake_deceleration))


func _ready() -> void:
	add_to_group("roadside")
	var stop := stopping_point(crawler)
	var forward := Vector3(-sin(crawler.heading), 0.0, -cos(crawler.heading))
	var right := Vector3(cos(crawler.heading), 0.0, -sin(crawler.heading))
	match kind:
		"hitchhiker":
			global_position = _side_spot(stop, forward, right, 2.0)
			_face(stop)
			var sable := _person(Dialogue.character("sable"), Vector3.ZERO)
			sable.aiming = true  # thumb out
		"trader":
			global_position = _side_spot(stop, forward, right, 3.0)
			_face(stop)
			_build_cart()
			_hollis_before = GameState.get_affinity(&"hollis")
			ToonMaterials.box(self, Vector3(0.6, 0.5, 0.6), Vector3(-0.9, 0.25, 0.2), Color(0.45, 0.33, 0.22))  # the crate
			var hollis := _person(Dialogue.character("hollis"), Vector3(-0.9, 0.0, -0.45))
			hollis.position.y = -0.3  # sitting on the crate, more or less
		"ambush":
			global_position = _ground(stop + forward * CHAIN_AHEAD)
			rotation.y = crawler.heading
			_build_barricade()
		"checkpoint":
			global_position = _ground(stop + forward * CHAIN_AHEAD)
			rotation.y = crawler.heading
			_build_checkpoint()
	EventBus.dialog_ended.connect(_on_dialog_ended)


func _physics_process(_delta: float) -> void:
	if crawler == null or not is_instance_valid(crawler):
		return
	if kind == "ambush" and not chains_snapped:
		var local := to_local(crawler.global_position)
		if absf(local.x) < CHAIN_HALF_WIDTH + 1.0 and absf(local.z) < 2.0:
			snap_chains()
	if kind == "checkpoint" and not boom_up and not boom_broken and not Dialogue.is_active:
		var local := to_local(crawler.global_position)
		if absf(local.x) < BOOM_HALF_WIDTH + 1.0 and absf(local.z) < 2.0:
			break_boom()
	if not _fading and global_position.distance_to(crawler.global_position) > LEAVE_DISTANCE:
		fade_out()


## The Crawler drove through: the chains part and the posts lean over.
func snap_chains() -> void:
	if chains_snapped:
		return
	chains_snapped = true
	AudioManager.play_sfx_at(&"clank", global_position, -2.0, 0.8)
	GameFeel.shake(3.0)
	for child in _chains.get_children():
		var post := child as Node3D
		if post.name.begins_with("Chain"):
			post.visible = false
		else:
			var lean := 1.0 if post.position.x > 0.0 else -1.0
			create_tween().tween_property(post, "rotation:z", -lean * 1.3, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_scatter()


## Paid, or talked through: the barrier swings up out of the way.
func lift_boom() -> void:
	if boom_up or boom_broken:
		return
	boom_up = true
	AudioManager.play_sfx_at(&"door", global_position, -6.0, 1.3)
	create_tween().tween_property(_boom, "rotation:z", deg_to_rad(80.0), 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Driven through with the barrier down: it snaps, the guards dive clear, and a
## Depot patrol comes after you. It costs hull unless you chose to ram it (with
## the plow, free) or the plow is fitted.
func break_boom() -> void:
	if boom_broken:
		return
	boom_broken = true
	var rammed := GameState.is_flag_set(&"checkpoint_ram")
	GameState.set_flag(&"checkpoint_ram", false)
	GameState.set_flag(&"checkpoint_run", int(GameState.get_flag(&"checkpoint_run", 0)) + 1)
	var damage := 0 if rammed or GameState.upgrade_bonus(&"ram_free") > 0.0 else maxi(8, 25 - GameState.upgrade_level(&"plating") * 7)
	if damage > 0:
		GameState.crawler_hull = maxf(GameState.crawler_hull - damage, 0.0)
		EventBus.toast.emit("-%d hull" % damage)
		Freight.jolt()
	AudioManager.play_sfx_at(&"crash", global_position, -2.0, 1.1)
	GameFeel.shake(4.0)
	var tween := create_tween().set_parallel()
	tween.tween_property(_boom, "rotation:z", deg_to_rad(-20.0), 0.25)
	tween.tween_property(_boom, "position:y", -0.9, 0.35)
	for guard in _guards:
		var away := Vector3(signf(guard.position.x) * 3.5, 0.0, 1.2)
		tween.tween_property(guard, "position", guard.position + away, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(guard, "rotation:z", -signf(guard.position.x) * 1.4, 0.45)
	var events := get_tree().get_first_node_in_group("road_events") as RoadEvents
	if events and not events.chase_active():
		events.start_chase()


func fade_out() -> void:
	_fading = true
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector3(1.0, 0.01, 1.0), 0.4)
	tween.tween_callback(queue_free)


func _on_dialog_ended(_id: StringName) -> void:
	if is_queued_for_deletion():
		return  # replaced by the next event's scene: that one answers
	match kind:
		"hitchhiker":
			if GameState.in_crew(&"sable"):
				_board(people[0])
		"trader":
			if GameState.get_affinity(&"hollis") > _hollis_before and _cart_wheel:
				# The wheel goes back on the axle.
				var tween := create_tween()
				tween.tween_property(_cart_wheel, "position", Vector3(0.95, 0.35, 0.0), 0.5)
				tween.parallel().tween_property(_cart_wheel, "rotation", Vector3(0.0, 0.0, PI * 0.5), 0.5)
				tween.parallel().tween_property(get_node("Cart"), "rotation:z", 0.0, 0.5)
		"ambush":
			if not GameState.is_flag_set(&"ambush_pending"):
				_scatter()
		"checkpoint":
			if GameState.is_flag_set(&"checkpoint_open"):
				GameState.set_flag(&"checkpoint_open", false)
				lift_boom()


## Someone climbs aboard: walk to the Crawler and vanish into it.
func _board(person: Humanoid) -> void:
	leaving = true
	person.aiming = false
	var target := person.get_parent_node_3d().to_local(crawler.global_position)
	var from := person.position
	person.rotation.y = atan2(-(target.x - from.x), -(target.z - from.z))
	var tween := create_tween()
	tween.tween_property(person, "position", from.lerp(target, 0.8), 1.1)
	tween.tween_property(person, "scale", Vector3(0.01, 0.01, 0.01), 0.2)
	tween.tween_callback(func() -> void:
		people.erase(person)
		person.queue_free())


## The scrappers dive out of the way of the Crawler.
func _scatter() -> void:
	for scrapper in _scrappers:
		if not is_instance_valid(scrapper) or scrapper.get_meta(&"scattered", false):
			continue
		scrapper.set_meta(&"scattered", true)
		var away := Vector3(signf(scrapper.position.x) * 4.0, 0.0, 1.5)
		var tween := create_tween()
		tween.tween_property(scrapper, "position", scrapper.position + away, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(scrapper, "rotation:z", -signf(scrapper.position.x) * 1.4, 0.45)


# --- Building ----------------------------------------------------------------

func _person(data: CharacterData, at: Vector3) -> Humanoid:
	var model := Humanoid.new()
	if data:
		model.coat_color = data.color
		model.skin_color = data.skin
		model.accent_color = data.accent.lightened(0.4)
		model.hat = data.hat
		model.hat_color = data.hat_color
		model.scarf = data.scarf
		model.backpack = data.backpack
	model.position = at
	add_child(model)
	people.append(model)
	return model


func _build_cart() -> void:
	var cart := ToonMaterials.pivot(self, Vector3(0.9, 0.0, 0.0), "Cart")
	var wood := Color(0.5, 0.36, 0.22)
	ToonMaterials.box(cart, Vector3(1.4, 0.5, 2.0), Vector3(0, 0.75, 0), wood)
	ToonMaterials.box(cart, Vector3(1.4, 0.1, 2.0), Vector3(0, 1.02, 0), wood.lightened(0.12))
	ToonMaterials.box(cart, Vector3(0.1, 0.1, 1.4), Vector3(0, 0.55, -1.6), wood.darkened(0.3))  # shaft
	# Fuel cans on the bed.
	for i in 3:
		ToonMaterials.box(cart, Vector3(0.3, 0.4, 0.22), Vector3(-0.35 + i * 0.35, 1.27, 0.5), Color(0.72, 0.24, 0.2))
	var hub := Color(0.28, 0.24, 0.22)
	ToonMaterials.cylinder(cart, 0.35, 0.12, Vector3(-0.75, 0.35, 0), hub).rotation.z = PI * 0.5
	# The other wheel lies flat beside the broken axle, and the cart lists.
	_cart_wheel = ToonMaterials.cylinder(self, 0.35, 0.12, Vector3(2.3, 0.06, 0.6), hub)
	cart.rotation.z = -0.18


func _build_barricade() -> void:
	_chains = ToonMaterials.pivot(self, Vector3.ZERO, "Chains")
	var post_color := Color(0.3, 0.27, 0.26)
	for side: float in [-1.0, 1.0]:
		var post := ToonMaterials.pivot(_chains, Vector3(CHAIN_HALF_WIDTH * side, 0.0, 0.0), "Post")
		ToonMaterials.box(post, Vector3(0.25, 1.3, 0.25), Vector3(0, 0.65, 0), post_color)
	for row in 2:
		var chain := ToonMaterials.box(_chains, Vector3(CHAIN_HALF_WIDTH * 2.0, 0.07, 0.07), Vector3(0, 0.55 + row * 0.4, 0), Color(0.55, 0.52, 0.5))
		chain.name = "Chain%d" % row
	# Car doors propped up on both shoulders, scrappers crouched behind.
	var doors := [Color(0.55, 0.3, 0.24), Color(0.4, 0.45, 0.5), Color(0.6, 0.55, 0.4)]
	var spots := [Vector3(-7.5, 0, -1.0), Vector3(7.2, 0, -0.6), Vector3(-8.8, 0, 0.6)]
	for i in 3:
		var spot: Vector3 = spots[i]
		ToonMaterials.box(self, Vector3(1.3, 1.0, 0.12), spot + Vector3(0, 0.5, 0.4), doors[i], Vector3(0, 0, 8.0 * (i - 1)))
		var scrapper := Humanoid.new()
		scrapper.coat_color = SCRAPPER_COAT
		scrapper.hat = Humanoid.Hat.HOOD
		scrapper.hat_color = SCRAPPER_HOOD
		scrapper.rifle = i != 1
		scrapper.position = spot + Vector3(0, -0.35, -0.3)
		scrapper.rotation.y = PI  # facing back down the road
		add_child(scrapper)
		_scrappers.append(scrapper)
		people.append(scrapper)


func _build_checkpoint() -> void:
	var post_color := Color(0.3, 0.3, 0.32)
	# The barrier pivots on its left-hand post; red and white stripes.
	ToonMaterials.box(self, Vector3(0.4, 1.3, 0.4), Vector3(-BOOM_HALF_WIDTH - 0.2, 0.65, 0), post_color)
	ToonMaterials.box(self, Vector3(0.25, 1.0, 0.25), Vector3(BOOM_HALF_WIDTH + 0.2, 0.5, 0), post_color)
	_boom = ToonMaterials.pivot(self, Vector3(-BOOM_HALF_WIDTH, 1.1, 0), "Boom")
	var stripes := 8
	for i in stripes:
		var length := BOOM_HALF_WIDTH * 2.0 / stripes
		ToonMaterials.box(_boom, Vector3(length, 0.18, 0.18), Vector3(length * (i + 0.5), 0, 0), Color(0.85, 0.2, 0.16) if i % 2 == 0 else Color(0.92, 0.9, 0.86))
	# The guard hut on the right shoulder, with a lit window and the Depot's sign.
	var hut := ToonMaterials.pivot(self, Vector3(BOOM_HALF_WIDTH + 2.6, 0, -1.2), "Hut")
	ToonMaterials.box(hut, Vector3(2.0, 2.2, 2.0), Vector3(0, 1.1, 0), Color(0.5, 0.52, 0.54))
	ToonMaterials.box(hut, Vector3(2.3, 0.2, 2.3), Vector3(0, 2.3, 0), Color(0.24, 0.27, 0.32))
	var window := ToonMaterials.box(hut, Vector3(1.0, 0.5, 0.05), Vector3(0, 1.4, 1.02), Color(1.0, 0.86, 0.45))
	window.set_instance_shader_parameter(&"tint", Color(1.0, 0.86, 0.45, 0.6))
	ToonMaterials.box(hut, Vector3(1.4, 0.5, 0.08), Vector3(0, 2.75, 0.6), Color(0.24, 0.42, 0.72))
	# Two guards in Depot grey, rifles, facing back down the road at you.
	for i in 2:
		var guard := Humanoid.new()
		guard.coat_color = DEPOT_COAT
		guard.hat = Humanoid.Hat.CAP
		guard.hat_color = DEPOT_CAP
		guard.rifle = true
		guard.position = Vector3(BOOM_HALF_WIDTH + 1.0, 0, 1.4) if i == 0 else Vector3(-BOOM_HALF_WIDTH - 1.2, 0, 0.8)
		guard.rotation.y = PI
		add_child(guard)
		_guards.append(guard)
		people.append(guard)


# --- Placing -----------------------------------------------------------------

## A clear spot beside the road near `stop`: right side first, then the left.
func _side_spot(stop: Vector3, forward: Vector3, right: Vector3, ahead: float) -> Vector3:
	for side: float in [1.0, -1.0]:
		for extra: float in [0.0, 2.0, -1.5]:
			var point := stop + forward * (ahead + extra) + right * SIDE_OFFSET * side
			var ground: Variant = _ground_at(point)
			if ground is Vector3 and _is_clear(ground) and _in_sight(stop, ground):
				return ground
	return _ground(stop + right * SIDE_OFFSET + forward * ahead)


func _face(point: Vector3) -> void:
	var to := point - global_position
	rotation.y = atan2(-to.x, -to.z)


func _ground(point: Vector3) -> Vector3:
	var hit: Variant = _ground_at(point)
	return hit if hit is Vector3 else Vector3(point.x, crawler.global_position.y - 0.5, point.z)


func _ground_at(point: Vector3) -> Variant:
	var space := crawler.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 20.0, point + Vector3.DOWN * 20.0, Layers.WORLD)
	query.exclude = [crawler.get_rid()]
	var hit := space.intersect_ray(query)
	if hit.is_empty() or hit.normal.y < 0.8:
		return null
	return hit.position


func _in_sight(from: Vector3, ground: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 1.0, ground + Vector3.UP * 1.0, Layers.WORLD)
	query.exclude = [crawler.get_rid()]
	return crawler.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _is_clear(ground: Vector3) -> bool:
	var params := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.5, 1.4, 3.5)
	params.shape = box
	params.transform = Transform3D(Basis(), ground + Vector3.UP * 0.9)
	params.collision_mask = Layers.WORLD
	params.exclude = [crawler.get_rid()]
	return crawler.get_world_3d().direct_space_state.intersect_shape(params, 1).is_empty()

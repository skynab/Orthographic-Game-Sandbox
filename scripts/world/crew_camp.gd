class_name CrewCamp
extends Node3D
## Lives on the ParkedCrawler: the crew stand around it while you're out on
## foot, so you can talk to them in any zone. Each member talks from
## `dialogue_file`, in the section named after their id. Anyone who already has
## an Npc of their own in this level (Juno at her pump) is left out.

const NPC_SCENE := preload("res://scenes/npcs/npc.tscn")
const BARKS := {
	&"juno": ["Engine's ticking nicely.", "Don't lean on the panels.", "I can hear that hull creaking."],
	&"sable": ["I'll watch the road.", "Quiet. Too quiet.", "Hurry up, courier."],
	&"marten": ["Mind the brakes. Our brakes.", "Ilse would like this spot.", "My feet still hurt."],
}

## Off: nobody comes out (the parked Crawler sets this from show_crew).
var enabled := true
@export_file("*.dlg") var dialogue_file := "res://data/dialogue/crew.dlg"
## Spots around the Crawler, in its own space, tried in order. One that's
## blocked by a wall, or too close to the player, is skipped.
@export var spots: PackedVector3Array = [
	Vector3(2.3, 0, 0.9), Vector3(2.4, 0, -1.3), Vector3(-2.3, 0, 0.7),
	Vector3(-2.4, 0, -1.4), Vector3(0.9, 0, 3.0), Vector3(-0.9, 0, -3.2),
]

## crew id -> the Npc standing here for them
var members: Dictionary = {}
var _queued := false


func _ready() -> void:
	add_to_group("crew_camp")
	EventBus.crew_changed.connect(_queue_refresh)
	EventBus.flag_changed.connect(func(_flag: StringName, _value: Variant) -> void: _queue_refresh())
	# Wait for the level's collision shapes (CSG builds them a frame late).
	await get_tree().physics_frame
	await get_tree().physics_frame
	refresh()


func _queue_refresh() -> void:
	if not _queued and is_inside_tree():
		_queued = true
		refresh.call_deferred()


## Bring out whoever's missing; send back anyone who left the crew.
func refresh() -> void:
	_queued = false
	if not is_inside_tree():
		return
	for id: StringName in members.keys():
		var npc: Npc = members[id]
		if not enabled or not GameState.in_crew(id) or _has_own_npc(id, npc):
			npc.queue_free()
			members.erase(id)
	if not enabled:
		return
	for id in GameState.crew:
		if members.has(id) or _has_own_npc(id, null):
			continue
		var data := Dialogue.character(String(id))
		var spot: Variant = _free_spot()
		if data == null or spot == null:
			continue
		var npc := NPC_SCENE.instantiate() as Npc
		npc.name = "Crew_" + String(id)
		npc.character = data
		npc.dialogue_file = dialogue_file
		npc.start_title = String(id)
		npc.barks = PackedStringArray(BARKS.get(id, []))
		var outward: Vector3 = (spot as Vector3) - global_position
		outward.y = 0.0
		npc.facing_degrees = rad_to_deg(Player.yaw_of(outward.normalized())) if outward.length() > 0.1 else 180.0
		get_parent().get_parent().add_child(npc)
		npc.global_position = spot
		npc.reset_physics_interpolation()
		members[id] = npc


func _has_own_npc(id: StringName, except: Npc) -> bool:
	for node in get_tree().get_nodes_in_group("npc"):
		var npc := node as Npc
		if npc and npc != except and not members.values().has(npc) and npc.character and npc.character.id == id and npc.visible:
			return true
	return false


## A spot clear of walls, props, the player and other crew, or null.
func _free_spot() -> Variant:
	var space := get_world_3d().direct_space_state
	var shape := SphereShape3D.new()
	shape.radius = 0.45
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	var crawler := get_parent() as CollisionObject3D
	if crawler:
		query.exclude = [crawler.get_rid()]
	var player := get_tree().get_first_node_in_group("player") as Node3D
	for local in spots:
		var at := global_transform * local
		at.y = global_position.y
		if player and player.global_position.distance_to(at) < 1.6:
			continue
		var taken := false
		for npc: Npc in members.values():
			if npc.global_position.distance_to(at) < 1.0:
				taken = true
		if taken:
			continue
		query.transform = Transform3D(Basis(), at + Vector3.UP * 0.9)
		if space.intersect_shape(query, 1).is_empty():
			return at
	return null

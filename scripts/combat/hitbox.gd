class_name Hitbox
extends Area3D
## Deals damage to Hurtboxes overlapping its CollisionShape3D child.
##
## It doesn't rely on Area monitoring (which reports overlaps a tick late):
## call begin() when an attack starts, then strike() on every tick the attack
## is live. Each Hurtbox is touched at most once per begin().

signal landed(hurtbox: Hurtbox, info: DamageInfo)

var _shape: CollisionShape3D
var _touched: Array[Hurtbox] = []


func _ready() -> void:
	monitoring = false
	monitorable = false
	for child in get_children():
		if child is CollisionShape3D:
			_shape = child
			break


func begin() -> void:
	_touched.clear()


## Returns how many hurtboxes took damage this call.
func strike(info: DamageInfo) -> int:
	if _shape == null or _shape.shape == null:
		return 0
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = _shape.shape
	params.transform = _shape.global_transform
	params.collision_mask = collision_mask
	params.collide_with_areas = true
	params.collide_with_bodies = false
	var landed_count := 0
	for result in get_world_3d().direct_space_state.intersect_shape(params, 16):
		var hurtbox := result.collider as Hurtbox
		if hurtbox == null or hurtbox in _touched or hurtbox.owner == owner:
			continue
		# A dodged hit (target invulnerable) still counts as touched.
		_touched.append(hurtbox)
		if hurtbox.receive(info):
			landed_count += 1
			landed.emit(hurtbox, info)
	return landed_count

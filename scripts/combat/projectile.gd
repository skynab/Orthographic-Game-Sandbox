class_name Projectile
extends Node3D
## A bullet. Ray-casts along its path each tick (so it can't tunnel through
## thin targets), damages the first Hurtbox it meets, and dies on world geometry.
## Passes through targets that are invulnerable (a dashing player).

@export var lifetime := 3.0

var velocity := Vector3.ZERO
var info: DamageInfo
var collision_mask := Layers.WORLD

var _age := 0.0
var _exclude: Array[RID] = []


## Call after adding the projectile to the tree.
func launch(origin: Vector3, new_velocity: Vector3, damage: DamageInfo, mask: int) -> void:
	global_position = origin
	velocity = new_velocity
	info = damage
	collision_mask = mask
	if velocity.length_squared() > 0.0001:
		look_at(origin + velocity, Vector3.UP)
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	_age += delta
	if _age > lifetime:
		queue_free()
		return
	var from := global_position
	var to := from + velocity * delta
	var query := PhysicsRayQueryParameters3D.create(from, to, collision_mask, _exclude)
	query.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		global_position = to
		return
	var hurtbox := hit.collider as Hurtbox
	if hurtbox == null:
		AudioManager.play_sfx_at(&"impact", global_position, -8.0)
		queue_free()
	elif hurtbox.receive(info) or hurtbox.last_blocked:
		queue_free()
	else:
		_exclude.append(hit.rid)
		global_position = to

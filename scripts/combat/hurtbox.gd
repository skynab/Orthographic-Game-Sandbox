class_name Hurtbox
extends Area3D
## The part of a character that can be hit. Put it on the player_hurtbox or
## enemy_hurtbox layer; Hitboxes and projectiles find it by shape queries.

signal hit(info: DamageInfo)

@export var health: HealthComponent

## True if the last receive() was stopped by a block (e.g. a shield), so a
## projectile knows to stop rather than pass through.
var last_blocked := false


func _ready() -> void:
	monitoring = false
	monitorable = true


## Returns true if the hit landed. An owner with `is_invulnerable == true`
## (the player mid-dash) ignores hits entirely.
func receive(info: DamageInfo) -> bool:
	last_blocked = false
	if owner and owner.get(&"is_invulnerable") == true:
		return false
	if owner and owner.has_method(&"blocks_hit") and owner.blocks_hit(info):
		last_blocked = true
		return false
	if health == null or not health.take_damage(info):
		return false
	hit.emit(info)
	return true

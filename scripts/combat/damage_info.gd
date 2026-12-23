class_name DamageInfo
extends RefCounted
## One hit, passed from whatever deals it through a Hurtbox to a HealthComponent.

var amount := 1
## World-space velocity pushed onto the target.
var knockback := Vector3.ZERO
var source: Node


static func create(damage: int, push: Vector3, from: Node) -> DamageInfo:
	var info := DamageInfo.new()
	info.amount = damage
	info.knockback = push
	info.source = from
	return info

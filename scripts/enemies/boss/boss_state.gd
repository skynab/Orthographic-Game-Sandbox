class_name BossState
extends EnemyState
## Base for boss states (the Sump Engine, the Dredger): shared access to the
## model, ring marker and hitboxes, and the boss's current phase.

@onready var model: BossModel = owner.get_node("Visual/Model")
@onready var ring: Node3D = owner.get_node("Ring")
@onready var slam_hitbox: Hitbox = owner.get_node("SlamHitbox")
@onready var charge_hitbox: Hitbox = owner.get_node("Visual/ChargeHitbox")


## A wind-up time, stretched by the slower-wind-ups assist.
func scaled(seconds: float) -> float:
	return seconds * Settings.windup_scale()


## 1 above 66% health, 2 above 33%, then 3.
func phase() -> int:
	var fraction := float(enemy.health.health) / enemy.health.max_health
	return 1 if fraction > 0.66 else (2 if fraction > 0.33 else 3)

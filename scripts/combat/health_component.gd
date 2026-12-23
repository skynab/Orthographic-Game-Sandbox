class_name HealthComponent
extends Node
## Hit points plus optional mercy invulnerability after each hit.

signal health_changed(current: int, maximum: int)
signal damaged(info: DamageInfo)
signal died

@export var max_health := 3
## Seconds of invulnerability after taking a hit (the player's mercy frames).
@export var hit_invulnerability := 0.0

var health := 0

var _clock := 0.0
var _invulnerable_until := 0.0


func _ready() -> void:
	health = max_health


func _physics_process(delta: float) -> void:
	_clock += delta


func is_dead() -> bool:
	return health <= 0


func is_invulnerable() -> bool:
	return _clock < _invulnerable_until


## Returns true if the damage was applied.
func take_damage(info: DamageInfo) -> bool:
	if is_dead() or is_invulnerable():
		return false
	health = maxi(health - info.amount, 0)
	_invulnerable_until = _clock + hit_invulnerability
	health_changed.emit(health, max_health)
	damaged.emit(info)
	if health == 0:
		died.emit()
	return true


func heal(amount: int) -> void:
	if is_dead():
		return
	health = mini(health + amount, max_health)
	health_changed.emit(health, max_health)

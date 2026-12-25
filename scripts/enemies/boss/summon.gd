extends BossState
## Roars and calls scrap hounds out of the floor at the "BossAdds" markers.

@export var rusher_scene: PackedScene
@export var duration := 0.9
@export var count := 2

var _t := 0.0
var _done := false


func enter(_msg: Dictionary) -> void:
	_t = 0.0
	_done = false
	AudioManager.play_sfx_at(&"roar", enemy.global_position, 0.0, 1.2, 0.0)
	model.glow = 1.0


func physics_update(delta: float) -> void:
	_t += delta
	enemy.brake(delta)
	if not _done and _t >= duration * 0.5:
		_done = true
		var markers := get_tree().get_nodes_in_group("boss_adds")
		markers.shuffle()
		for i in mini(count, markers.size()):
			var add := rusher_scene.instantiate() as Enemy
			enemy.get_parent().add_child(add)
			add.global_position = (markers[i] as Node3D).global_position
			add.reset_physics_interpolation()
	if _t >= duration:
		model.glow = 0.3
		machine.transition_to(&"Recover", {"duration": 0.6})

extends PlayerState
## Use a med-kit: a short channel at crawling speed. Getting hit interrupts it
## (via Hurt) and dashing cancels it; either way the kit isn't spent.

@export var channel_time := 0.6
@export var move_speed_scale := 0.25

var _t := 0.0


func enter(_msg: Dictionary) -> void:
	_t = 0.0


func exit() -> void:
	GameFeel.set_tint(player.visual, Color(0, 0, 0, 0))


func physics_update(delta: float) -> void:
	_t += delta
	player.apply_movement(player.get_move_input(), player.move_speed * move_speed_scale, delta)
	var pulse := 0.25 + 0.2 * sin(_t * 30.0)
	GameFeel.set_tint(player.visual, Color(0.5, 1.0, 0.6, pulse))
	if player.try_dash():
		return
	if _t >= channel_time:
		player.use_medkit()
		machine.transition_to(&"Move")

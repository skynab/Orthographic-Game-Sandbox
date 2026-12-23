extends Label
## Corner readout for tuning (frame rate, pixel snap, player state, input
## device). Hidden by default; F3 toggles it.


func _ready() -> void:
	visible = false


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("debug_toggle_overlay"):
		visible = not visible
	if not visible:
		return
	var lines := PackedStringArray()
	lines.append("FPS %d" % Engine.get_frames_per_second())

	var cam := get_tree().get_first_node_in_group("pixel_camera") as PixelCamera
	if cam:
		lines.append("Pixel snap: %s  [F1]" % ("ON" if cam.snap_enabled else "OFF"))

	var player := get_tree().get_first_node_in_group("player") as Player
	if player:
		lines.append("State: %s  speed %.1f" % [player.state_machine.current_name(), player.horizontal_speed()])
		lines.append("Dash chain: %d/%d" % [player.dash_state.chain_count, player.dash_state.max_chain])
	var crawler := get_tree().get_first_node_in_group("crawler") as Crawler
	if crawler:
		lines.append("Crawler: fwd %.1f  slip %.1f" % [crawler.forward_speed, crawler.lateral_speed])
	lines.append("Input: %s" % ("gamepad" if InputMode.using_gamepad else "mouse + keyboard"))
	text = "\n".join(lines)

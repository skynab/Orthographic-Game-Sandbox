extends Label
## Small corner readout for tuning the render pipeline and movement.


func _process(_delta: float) -> void:
	var lines := PackedStringArray()
	lines.append("FPS %d" % Engine.get_frames_per_second())

	var cam := get_tree().get_first_node_in_group("pixel_camera") as PixelCamera
	if cam:
		lines.append("Pixel snap: %s  [F1]" % ("ON" if cam.snap_enabled else "OFF"))

	var player := get_tree().get_first_node_in_group("player") as Player
	if player:
		lines.append("State: %s  speed %.1f" % [player.state_machine.current_name(), player.horizontal_speed()])
		lines.append("Dash chain: %d/%d" % [player.dash_state.chain_count, player.dash_state.max_chain])
	lines.append("Input: %s" % ("gamepad" if InputMode.using_gamepad else "mouse + keyboard"))
	text = "\n".join(lines)

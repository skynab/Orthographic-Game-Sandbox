extends Label
## Small corner readout for tuning the render pipeline.


func _process(_delta: float) -> void:
	var cam := get_tree().get_first_node_in_group("pixel_camera") as PixelCamera
	var lines := PackedStringArray()
	lines.append("FPS %d" % Engine.get_frames_per_second())
	if cam:
		lines.append("Pixel snap: %s  [F1]" % ("ON" if cam.snap_enabled else "OFF"))
		lines.append("Sub-pixel: %.2f, %.2f" % [cam.pixel_offset.x, cam.pixel_offset.y])
	text = "\n".join(lines)

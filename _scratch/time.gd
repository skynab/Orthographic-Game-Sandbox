extends SceneTree
func _init() -> void:
	var total := 0.0
	for t in MusicComposer.track_names():
		var t0 := Time.get_ticks_msec()
		var buf := MusicComposer.render(t)
		var ms := Time.get_ticks_msec() - t0
		total += ms
		print("%s  %.1f s audio  %d ms" % [t, buf.size() / float(ChipSynth.RATE), ms])
	print("total %d ms" % total)
	quit()

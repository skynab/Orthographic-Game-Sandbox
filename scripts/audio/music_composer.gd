class_name MusicComposer
## Writes and renders the game's music: short chiptune loops built from a chord
## progression and a style (bass, arpeggio, lead melody and drums), with a
## seeded random melody so each track is always the same. Rendering happens on
## a background thread (see AudioManager) and is cached in user://.
##
## Bump VERSION whenever a track changes, so old caches are ignored.

const VERSION := 1
const STEPS_PER_BAR := 16

## name -> definition. Chords: [root midi note, "maj" | "min" | "dom"], one per bar.
const TRACKS := {
	&"hub": {"bpm": 80, "seed": 11, "chords": [[57, "min"], [57, "min"], [53, "maj"], [53, "maj"], [48, "maj"], [48, "maj"], [55, "maj"], [52, "maj"]],
		"bass": "half", "arp": "eighths", "lead": "sparse", "drums": "soft"},
	&"road": {"bpm": 112, "seed": 23, "chords": [[50, "min"], [46, "maj"], [53, "maj"], [48, "maj"], [50, "min"], [46, "maj"], [53, "maj"], [57, "maj"]],
		"bass": "pulse", "arp": "sixteenths", "lead": "melody", "drums": "beat"},
	&"combat": {"bpm": 138, "seed": 37, "chords": [[52, "min"], [52, "min"], [48, "maj"], [50, "maj"], [52, "min"], [52, "min"], [47, "maj"], [47, "dom"]],
		"bass": "riff", "arp": "none", "lead": "stabs", "drums": "drive"},
	&"station": {"bpm": 90, "seed": 41, "chords": [[54, "min"], [50, "maj"], [47, "min"], [49, "maj"], [54, "min"], [50, "maj"], [52, "maj"], [49, "dom"]],
		"bass": "half", "arp": "eighths", "lead": "sparse", "drums": "tick"},
	&"boss": {"bpm": 150, "seed": 53, "chords": [[48, "min"], [48, "min"], [44, "maj"], [43, "dom"], [48, "min"], [48, "min"], [49, "maj"], [43, "dom"]],
		"bass": "riff", "arp": "sixteenths", "lead": "melody", "drums": "drive"},
	&"dam": {"bpm": 96, "seed": 61, "chords": [[50, "min"], [53, "maj"], [48, "maj"], [55, "maj"], [50, "min"], [53, "maj"], [57, "min"], [57, "dom"]],
		"bass": "pulse", "arp": "eighths", "lead": "sparse", "drums": "tick"},
	&"reach": {"bpm": 100, "seed": 71, "chords": [[52, "min"], [48, "maj"], [55, "maj"], [50, "maj"], [52, "min"], [48, "maj"], [45, "min"], [47, "dom"]],
		"bass": "pulse", "arp": "sixteenths", "lead": "sparse", "drums": "beat"},
	&"market": {"bpm": 92, "seed": 79, "chords": [[50, "maj"], [55, "maj"], [52, "min"], [57, "maj"], [50, "maj"], [55, "maj"], [57, "maj"], [50, "maj"]],
		"bass": "half", "arp": "eighths", "lead": "melody", "drums": "soft"},
	&"ending": {"bpm": 72, "seed": 67, "chords": [[48, "maj"], [55, "maj"], [57, "min"], [53, "maj"], [48, "maj"], [55, "maj"], [53, "maj"], [55, "maj"]],
		"bass": "half", "arp": "eighths", "lead": "melody", "drums": "soft"},
}

const S := ChipSynth.Wave.SQUARE
const T := ChipSynth.Wave.TRIANGLE
const N := ChipSynth.Wave.NOISE
const I := ChipSynth.Wave.SINE


static func track_names() -> Array:
	return TRACKS.keys()


static func render(track: StringName) -> PackedFloat32Array:
	var def: Dictionary = TRACKS[track]
	var step := 60.0 / float(def.bpm) / 4.0
	var chords: Array = def.chords
	var bars := chords.size()
	var buf := ChipSynth.buffer(bars * STEPS_PER_BAR * step + 0.05)
	var rng := RandomNumberGenerator.new()
	rng.seed = def.seed
	for bar in bars:
		var chord: Array = chords[bar]
		var tones := _chord_tones(chord[0], chord[1])
		var t0 := bar * STEPS_PER_BAR * step
		_bass(buf, t0, step, tones, def.bass)
		_arp(buf, t0, step, tones, def.arp)
		_drums(buf, t0, step, def.drums, bar)
	_lead(buf, step, chords, def.lead, rng)
	# The loop must be exactly the song length.
	buf.resize(int(bars * STEPS_PER_BAR * step * ChipSynth.RATE))
	return buf


static func _chord_tones(root: int, quality: String) -> Array[int]:
	var third := 3 if quality == "min" else 4
	var tones: Array[int] = [root, root + third, root + 7, root + 12]
	if quality == "dom":
		tones[3] = root + 10
	return tones


static func _bass(buf: PackedFloat32Array, t0: float, step: float, tones: Array[int], style: String) -> void:
	var root := float(tones[0] - 12)
	match style:
		"half":
			for k in 2:
				var note := root if k == 0 else root + 7.0
				_note(buf, t0 + k * 8 * step, 7.6 * step, T, note, 0.34)
		"pulse":
			for k in 8:
				_note(buf, t0 + k * 2 * step, 1.7 * step, T, root + (12.0 if k % 4 == 3 else 0.0), 0.34)
		"riff":
			var pattern := [0, 0, 12, 0, 7, 0, 12, 10, 0, 0, 12, 0, 7, 12, 10, 7]
			for k in 16:
				_note(buf, t0 + k * step, 0.85 * step, T, root + pattern[k], 0.32)


static func _arp(buf: PackedFloat32Array, t0: float, step: float, tones: Array[int], style: String) -> void:
	var order := [0, 1, 2, 3, 2, 1, 0, 1]
	match style:
		"eighths":
			for k in 8:
				_note(buf, t0 + k * 2 * step, 1.6 * step, S, float(tones[order[k]] + 12), 0.06, 0.25)
		"sixteenths":
			for k in 16:
				_note(buf, t0 + k * step, 0.8 * step, S, float(tones[order[k % 8]] + 12), 0.05, 0.25)


static func _drums(buf: PackedFloat32Array, t0: float, step: float, style: String, bar: int) -> void:
	var kicks: Array = []
	var snares: Array = []
	var hats: Array = []
	match style:
		"soft":
			kicks = [0]
			hats = [0, 4, 8, 12]
		"tick":
			hats = [0, 6, 8, 14]
			kicks = [0] if bar % 2 == 0 else []
		"beat":
			kicks = [0, 8, 10]
			snares = [4, 12]
			hats = [0, 2, 4, 6, 8, 10, 12, 14]
		"drive":
			kicks = [0, 3, 6, 8, 11, 14]
			snares = [4, 12]
			hats = range(16)
	for k in kicks:
		ChipSynth.add_tone(buf, t0 + k * step, 0.14, I, 150.0, 42.0, 0.55, 0.001, 0.05)
	for k in snares:
		ChipSynth.add_tone(buf, t0 + k * step, 0.16, N, 6000.0, 5000.0, 0.28, 0.001, 0.05, 0.5, 3 + k)
		ChipSynth.add_tone(buf, t0 + k * step, 0.08, T, 220.0, 170.0, 0.18, 0.001, 0.04)
	for k in hats:
		ChipSynth.add_tone(buf, t0 + k * step, 0.035, N, 12000.0, 12000.0, 0.07 if k % 4 == 0 else 0.045, 0.001, 0.012, 0.5, 9 + k)


static func _lead(buf: PackedFloat32Array, step: float, chords: Array, style: String, rng: RandomNumberGenerator) -> void:
	if style == "none":
		return
	var rhythms: Array = []
	match style:
		"sparse":
			rhythms = [[0, 8], [0, 6, 12], [4, 8], [0, 12]]
		"melody":
			rhythms = [[0, 2, 4, 6, 10, 12], [0, 3, 6, 8, 12, 14], [0, 4, 6, 8, 10], [2, 4, 8, 12, 14]]
		"stabs":
			rhythms = [[0, 3, 6], [0, 2, 8, 11], [0, 6, 10], [4, 6, 12, 14]]
	# Write four bars, then repeat them with a new ending.
	var phrase: Array = []
	var last_note := 0
	for bar in 4:
		var tones := _chord_tones(chords[bar][0], chords[bar][1])
		var hits: Array = rhythms[rng.randi() % rhythms.size()]
		for hit in hits:
			var choice := tones[rng.randi() % 3] + 12
			if last_note != 0 and absi(choice - last_note) > 7:
				choice -= 12 if choice > last_note else -12
			last_note = choice
			phrase.append([bar, hit, choice])
	var events: Array = phrase.duplicate(true)
	for event in phrase:
		var bar: int = event[0] + 4
		var note: int = event[2]
		if bar == 7:
			var tones := _chord_tones(chords[7][0], chords[7][1])
			note = tones[rng.randi() % 3] + 12
		events.append([bar, event[1], note])
	for i in events.size():
		var event: Array = events[i]
		var start_step: int = event[0] * STEPS_PER_BAR + event[1]
		var next_step: int = chords.size() * STEPS_PER_BAR
		if i + 1 < events.size():
			next_step = events[i + 1][0] * STEPS_PER_BAR + events[i + 1][1]
		var length := minf((next_step - start_step) * step - 0.02, 6.0 * step)
		var volume := 0.12 if style != "stabs" else 0.1
		_note(buf, start_step * step, length, S, float(event[2]), volume, 0.25 if style != "stabs" else 0.5)


static func _note(buf: PackedFloat32Array, start: float, length: float, wave: int, midi: float,
		volume: float, duty: float = 0.5) -> void:
	var hz := ChipSynth.midi_to_hz(midi)
	ChipSynth.add_tone(buf, start, length, wave, hz, hz, volume, 0.004, 0.0 if wave == T else length * 1.5, duty)

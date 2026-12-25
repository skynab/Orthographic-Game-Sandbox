class_name MusicComposer
## Writes and renders the game's music: chiptune songs built from an 8-bar chord
## progression and a style (bass, arpeggio, lead melody and drums), with a
## seeded random melody so each track is always the same. Rendering happens on
## a background thread (see AudioManager) and is cached in user://.
##
## Each track is a 32-bar song in four sections (FORM) before it loops:
## - A:  the progression and its melody, a phrase and its answer
## - A2: the phrase again, then a new answer; the arpeggio runs the other way
## - B:  a bridge up a fourth, thinner drums, held bass and a slow countermelody,
##       ending on the progression's last two bars to lead home
## - A3: the melody an octave up, in a thinner voice
## A drum fill closes each section.
##
## Bump VERSION whenever a track changes, so old caches are ignored.

const VERSION := 2
const STEPS_PER_BAR := 16
const BARS_PER_SECTION := 8
const FORM := ["A", "A2", "B", "A3"]
## The loudest a track may peak (1.0 clips).
const PEAK := 0.95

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
	# The Ashway: a climbing road in a minor mode, and Kiln's slow hub tune.
	&"ashway": {"bpm": 106, "seed": 83, "chords": [[45, "min"], [43, "maj"], [41, "maj"], [43, "maj"], [45, "min"], [48, "maj"], [41, "maj"], [44, "dom"]],
		"bass": "pulse", "arp": "sixteenths", "lead": "melody", "drums": "beat"},
	&"kiln": {"bpm": 84, "seed": 89, "chords": [[52, "min"], [48, "maj"], [50, "maj"], [52, "min"], [45, "min"], [48, "maj"], [50, "maj"], [47, "dom"]],
		"bass": "half", "arp": "eighths", "lead": "sparse", "drums": "soft"},
	&"ending": {"bpm": 72, "seed": 67, "chords": [[48, "maj"], [55, "maj"], [57, "min"], [53, "maj"], [48, "maj"], [55, "maj"], [53, "maj"], [55, "maj"]],
		"bass": "half", "arp": "eighths", "lead": "melody", "drums": "soft"},
}

const S := ChipSynth.Wave.SQUARE
const T := ChipSynth.Wave.TRIANGLE
const N := ChipSynth.Wave.NOISE
const I := ChipSynth.Wave.SINE


static func track_names() -> Array:
	return TRACKS.keys()


## How many bars a track runs before it loops.
static func song_bars() -> int:
	return FORM.size() * BARS_PER_SECTION


## The chords of each bar of the whole song (for tests and the renderer).
static func song_chords(track: StringName) -> Array:
	var chords: Array = TRACKS[track].chords
	var out: Array = []
	for section in FORM:
		out.append_array(_bridge(chords) if section == "B" else chords)
	return out


static func render(track: StringName) -> PackedFloat32Array:
	var def: Dictionary = TRACKS[track]
	var step := 60.0 / float(def.bpm) / 4.0
	var chords: Array = def.chords
	var bars := song_bars()
	var buf := ChipSynth.buffer(bars * STEPS_PER_BAR * step + 0.05)
	var rng := RandomNumberGenerator.new()
	rng.seed = def.seed
	var bridge := _bridge(chords)
	# The main melody's opening phrase, shared by every A section.
	var phrase := _phrase(chords, String(def.lead), rng)
	for s in FORM.size():
		var section: String = FORM[s]
		var progression: Array = bridge if section == "B" else chords
		var bar0 := s * BARS_PER_SECTION
		for bar in BARS_PER_SECTION:
			var chord: Array = progression[bar]
			var tones := _chord_tones(chord[0], chord[1])
			var t0 := (bar0 + bar) * STEPS_PER_BAR * step
			var last := bar == BARS_PER_SECTION - 1
			if section == "B":
				_bass(buf, t0, step, tones, "half" if def.bass != "half" else "whole")
				_arp(buf, t0, step, tones, "eighths" if def.arp != "none" else "none", false, 0.75)
				_drums(buf, t0, step, _thinner(String(def.drums)), bar, last)
			else:
				_bass(buf, t0, step, tones, String(def.bass))
				_arp(buf, t0, step, tones, String(def.arp), section == "A2")
				_drums(buf, t0, step, String(def.drums), bar, last)
		var events: Array = []
		match section:
			"A":
				events = _answered(phrase, chords, rng, false)
			"A2":
				events = _answered(phrase, chords, rng, true, String(def.lead))
			"B":
				events = _countermelody(bridge, rng)
			"A3":
				events = _answered(phrase, chords, rng, false)
		_play_lead(buf, bar0, step, events, String(def.lead), section)
	# The loop must be exactly the song length.
	buf.resize(int(bars * STEPS_PER_BAR * step * ChipSynth.RATE))
	# Where the voices pile up, bring the whole track down rather than clip.
	var peak := 0.0
	for v in buf:
		peak = maxf(peak, absf(v))
	if peak > PEAK:
		var gain := PEAK / peak
		for i in buf.size():
			buf[i] *= gain
	return buf


## The bridge: the first half of the progression up a fourth, twice over, then
## the progression's own last two bars to lead back to the top.
static func _bridge(chords: Array) -> Array:
	var out: Array = []
	for bar in 6:
		var chord: Array = chords[bar % 4]
		var root: int = chord[0] + 5
		if root > 57:
			root -= 12
		out.append([root, chord[1]])
	out.append(chords[6])
	out.append(chords[7])
	return out


## One step down in busyness, for the bridge.
static func _thinner(drums: String) -> String:
	match drums:
		"drive":
			return "beat"
		"beat":
			return "tick"
		"tick":
			return "soft"
	return "kick"


static func _chord_tones(root: int, quality: String) -> Array[int]:
	var third := 3 if quality == "min" else 4
	var tones: Array[int] = [root, root + third, root + 7, root + 12]
	if quality == "dom":
		tones[3] = root + 10
	return tones


static func _bass(buf: PackedFloat32Array, t0: float, step: float, tones: Array[int], style: String) -> void:
	var root := float(tones[0] - 12)
	match style:
		"whole":
			_note(buf, t0, 15.6 * step, T, root, 0.3)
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


static func _arp(buf: PackedFloat32Array, t0: float, step: float, tones: Array[int], style: String,
		downward: bool = false, gain: float = 1.0) -> void:
	var order := [3, 2, 1, 0, 1, 2, 3, 2] if downward else [0, 1, 2, 3, 2, 1, 0, 1]
	match style:
		"eighths":
			for k in 8:
				_note(buf, t0 + k * 2 * step, 1.6 * step, S, float(tones[order[k]] + 12), 0.06 * gain, 0.25)
		"sixteenths":
			for k in 16:
				_note(buf, t0 + k * step, 0.8 * step, S, float(tones[order[k % 8]] + 12), 0.05 * gain, 0.25)


static func _drums(buf: PackedFloat32Array, t0: float, step: float, style: String, bar: int, fill: bool = false) -> void:
	var kicks: Array = []
	var snares: Array = []
	var hats: Array = []
	match style:
		"kick":
			kicks = [0] if bar % 2 == 0 else []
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
	if fill:
		# The last beat of a section: a roll into the next (just toms when it's quiet).
		hats = hats.filter(func(k: int) -> bool: return k < 12)
		if style in ["beat", "drive"]:
			snares = snares.filter(func(k: int) -> bool: return k < 12) + [12, 13, 14, 15]
		else:
			for k in [12, 14]:
				ChipSynth.add_tone(buf, t0 + k * step, 0.12, T, 196.0 - k * 4.0, 120.0, 0.22, 0.001, 0.05)
	for k in kicks:
		ChipSynth.add_tone(buf, t0 + k * step, 0.14, I, 150.0, 42.0, 0.55, 0.001, 0.05)
	for k in snares:
		var roll: float = 0.6 + 0.1 * (k - 12) if fill and k >= 12 else 1.0
		ChipSynth.add_tone(buf, t0 + k * step, 0.16, N, 6000.0, 5000.0, 0.28 * roll, 0.001, 0.05, 0.5, 3 + k)
		ChipSynth.add_tone(buf, t0 + k * step, 0.08, T, 220.0, 170.0, 0.18, 0.001, 0.04)
	for k in hats:
		ChipSynth.add_tone(buf, t0 + k * step, 0.035, N, 12000.0, 12000.0, 0.07 if k % 4 == 0 else 0.045, 0.001, 0.012, 0.5, 9 + k)


## The rhythms a lead style picks from, one per bar.
static func _rhythms(style: String) -> Array:
	match style:
		"sparse":
			return [[0, 8], [0, 6, 12], [4, 8], [0, 12]]
		"melody":
			return [[0, 2, 4, 6, 10, 12], [0, 3, 6, 8, 12, 14], [0, 4, 6, 8, 10], [2, 4, 8, 12, 14]]
		"stabs":
			return [[0, 3, 6], [0, 2, 8, 11], [0, 6, 10], [4, 6, 12, 14]]
	return []


## A four-bar phrase over `chords` starting at `first_bar`: [bar, step, note]
## events on chord tones, kept within a fifth of each other.
static func _phrase(chords: Array, style: String, rng: RandomNumberGenerator, first_bar: int = 0) -> Array:
	var rhythms := _rhythms(style)
	var phrase: Array = []
	if rhythms.is_empty():
		return phrase
	var last_note := 0
	for bar in range(first_bar, first_bar + 4):
		var tones := _chord_tones(chords[bar][0], chords[bar][1])
		var hits: Array = rhythms[rng.randi() % rhythms.size()]
		for hit in hits:
			var choice := tones[rng.randi() % 3] + 12
			if last_note != 0 and absi(choice - last_note) > 7:
				choice -= 12 if choice > last_note else -12
			last_note = choice
			phrase.append([bar, hit, choice])
	return phrase


## The phrase, then its answer over bars 4-7: the phrase again with a new last
## bar, or (`fresh`) a new phrase altogether.
static func _answered(phrase: Array, chords: Array, rng: RandomNumberGenerator, fresh: bool, style: String = "") -> Array:
	var events: Array = phrase.duplicate(true)
	if fresh and not style.is_empty():
		events.append_array(_phrase(chords, style, rng, 4))
		return events
	for event in phrase:
		var bar: int = event[0] + 4
		var note: int = event[2]
		if bar == 7:
			var tones := _chord_tones(chords[7][0], chords[7][1])
			note = tones[rng.randi() % 3] + 12
		events.append([bar, event[1], note])
	return events


## The bridge's slow line: a held third or fifth for each bar, a step from the
## last where it can be.
static func _countermelody(chords: Array, rng: RandomNumberGenerator) -> Array:
	var events: Array = []
	var last_note := 0
	for bar in chords.size():
		var tones := _chord_tones(chords[bar][0], chords[bar][1])
		var options := [tones[1] + 12, tones[2] + 12, tones[1] + 24]
		var best: int = options[rng.randi() % 2]
		if last_note != 0:
			for option: int in options:
				if absi(option - last_note) < absi(best - last_note):
					best = option
		last_note = best
		events.append([bar, 0, best])
		if bar % 2 == 1:
			events.append([bar, 8, tones[2] + 12])
	return events


## Play a section's lead `events` (bars relative to `bar0`). Each note holds
## until the next one (at most 6 steps, longer in the bridge).
static func _play_lead(buf: PackedFloat32Array, bar0: int, step: float, events: Array, style: String, section: String) -> void:
	if style == "none" or events.is_empty():
		return
	var octave := 12.0 if section == "A3" else 0.0
	var duty := 0.125 if section == "A3" else (0.5 if style == "stabs" else 0.25)
	var volume := 0.1 if style == "stabs" else 0.12
	var longest := 6.0
	if section == "B":
		volume = 0.085
		longest = 14.0
		duty = 0.5
	elif section == "A3":
		volume *= 0.8
	var section_end := BARS_PER_SECTION * STEPS_PER_BAR
	for i in events.size():
		var event: Array = events[i]
		var start_step: int = event[0] * STEPS_PER_BAR + event[1]
		var next_step: int = section_end
		if i + 1 < events.size():
			next_step = events[i + 1][0] * STEPS_PER_BAR + events[i + 1][1]
		var length := minf((next_step - start_step) * step - 0.02, longest * step)
		_note(buf, (bar0 * STEPS_PER_BAR + start_step) * step, length, S, float(event[2]) + octave, volume, duty)


static func _note(buf: PackedFloat32Array, start: float, length: float, wave: int, midi: float,
		volume: float, duty: float = 0.5) -> void:
	var hz := ChipSynth.midi_to_hz(midi)
	ChipSynth.add_tone(buf, start, length, wave, hz, hz, volume, 0.004, 0.0 if wave == T else length * 1.5, duty)

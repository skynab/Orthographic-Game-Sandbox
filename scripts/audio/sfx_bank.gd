class_name SfxBank
## Recipes for every sound effect, rendered with ChipSynth at startup.
## Each recipe is a list of tones:
##   [start, length, wave, freq, freq_end, volume, attack, decay, duty]

const S := ChipSynth.Wave.SQUARE
const T := ChipSynth.Wave.TRIANGLE
const W := ChipSynth.Wave.SAW
const N := ChipSynth.Wave.NOISE
const I := ChipSynth.Wave.SINE

const RECIPES := {
	# UI
	&"ui_move": [[0.0, 0.03, S, 880.0, 880.0, 0.12, 0.002, 0.0, 0.5]],
	&"ui_select": [[0.0, 0.05, S, 660.0, 660.0, 0.14, 0.002, 0.0, 0.5], [0.05, 0.07, S, 990.0, 990.0, 0.14, 0.002, 0.04, 0.5]],
	&"toast": [[0.0, 0.08, I, 880.0, 880.0, 0.2, 0.004, 0.05, 0.5], [0.07, 0.14, I, 1320.0, 1320.0, 0.18, 0.004, 0.07, 0.5]],
	&"radio": [[0.0, 0.05, N, 7000.0, 7000.0, 0.16, 0.001, 0.02, 0.5], [0.04, 0.04, S, 1400.0, 1400.0, 0.08, 0.001, 0.0, 0.25]],
	# Player
	&"dash": [[0.0, 0.16, N, 5000.0, 1500.0, 0.22, 0.01, 0.06, 0.5], [0.0, 0.14, I, 520.0, 180.0, 0.18, 0.005, 0.06, 0.5]],
	&"swing": [[0.0, 0.09, N, 3500.0, 1200.0, 0.16, 0.01, 0.03, 0.5], [0.0, 0.08, T, 320.0, 160.0, 0.12, 0.004, 0.04, 0.5]],
	&"hit": [[0.0, 0.07, N, 4000.0, 2000.0, 0.35, 0.001, 0.025, 0.5], [0.0, 0.11, S, 190.0, 60.0, 0.28, 0.001, 0.05, 0.5]],
	&"shot": [[0.0, 0.12, S, 900.0, 180.0, 0.22, 0.001, 0.05, 0.25], [0.0, 0.06, N, 6000.0, 3000.0, 0.22, 0.001, 0.02, 0.5]],
	&"dry_fire": [[0.0, 0.03, S, 1800.0, 1800.0, 0.12, 0.001, 0.0, 0.5]],
	&"hurt": [[0.0, 0.22, S, 320.0, 90.0, 0.26, 0.002, 0.1, 0.5], [0.0, 0.1, N, 3000.0, 1000.0, 0.22, 0.001, 0.04, 0.5]],
	&"heal": [[0.0, 0.09, T, 523.0, 523.0, 0.22, 0.004, 0.0, 0.5], [0.08, 0.09, T, 659.0, 659.0, 0.22, 0.004, 0.0, 0.5], [0.16, 0.18, T, 784.0, 784.0, 0.22, 0.004, 0.08, 0.5]],
	&"player_down": [[0.0, 0.7, S, 400.0, 60.0, 0.24, 0.005, 0.3, 0.5], [0.0, 0.4, N, 2000.0, 400.0, 0.18, 0.005, 0.15, 0.5]],
	# Enemies
	&"telegraph": [[0.0, 0.07, S, 520.0, 520.0, 0.12, 0.002, 0.0, 0.25], [0.12, 0.07, S, 620.0, 620.0, 0.12, 0.002, 0.0, 0.25]],
	&"lunge": [[0.0, 0.2, W, 140.0, 320.0, 0.18, 0.01, 0.1, 0.5], [0.0, 0.18, N, 2500.0, 4500.0, 0.14, 0.01, 0.08, 0.5]],
	&"enemy_shot": [[0.0, 0.16, T, 560.0, 300.0, 0.24, 0.002, 0.07, 0.5], [0.0, 0.05, N, 4000.0, 4000.0, 0.12, 0.001, 0.02, 0.5]],
	&"enemy_hurt": [[0.0, 0.08, S, 260.0, 140.0, 0.2, 0.001, 0.04, 0.25], [0.0, 0.05, N, 5000.0, 2000.0, 0.2, 0.001, 0.02, 0.5]],
	&"enemy_die": [[0.0, 0.32, N, 3000.0, 300.0, 0.3, 0.002, 0.12, 0.5], [0.0, 0.3, S, 220.0, 40.0, 0.22, 0.002, 0.12, 0.5]],
	&"impact": [[0.0, 0.06, N, 5000.0, 2000.0, 0.18, 0.001, 0.02, 0.5]],
	&"step": [[0.0, 0.045, N, 1600.0, 500.0, 0.14, 0.001, 0.015, 0.5]],
	&"thump": [[0.0, 0.2, N, 900.0, 200.0, 0.3, 0.001, 0.08, 0.5], [0.0, 0.22, I, 110.0, 50.0, 0.34, 0.001, 0.1, 0.5]],
	&"whistle": [[0.75, 0.42, I, 1900.0, 700.0, 0.1, 0.02, 0.05, 0.5]],
	&"clank": [[0.0, 0.12, S, 1300.0, 1100.0, 0.2, 0.001, 0.05, 0.25], [0.0, 0.1, S, 1960.0, 1800.0, 0.12, 0.001, 0.04, 0.5], [0.0, 0.04, N, 8000.0, 8000.0, 0.18, 0.001, 0.015, 0.5]],
	&"wave_start": [[0.0, 0.22, S, 220.0, 220.0, 0.16, 0.01, 0.0, 0.5], [0.22, 0.36, S, 330.0, 330.0, 0.16, 0.01, 0.2, 0.5], [0.0, 0.58, T, 110.0, 110.0, 0.2, 0.01, 0.3, 0.5]],
	&"wave_clear": [[0.0, 0.1, S, 523.0, 523.0, 0.14, 0.004, 0.0, 0.5], [0.1, 0.1, S, 659.0, 659.0, 0.14, 0.004, 0.0, 0.5], [0.2, 0.1, S, 784.0, 784.0, 0.14, 0.004, 0.0, 0.5], [0.3, 0.3, S, 1046.0, 1046.0, 0.14, 0.004, 0.15, 0.5]],
	# World
	&"rumble": [[0.0, 1.4, S, 55.0, 48.0, 0.18, 0.05, 0.0, 0.5], [0.0, 1.4, N, 300.0, 200.0, 0.16, 0.05, 0.0, 0.5]],
	&"crash": [[0.0, 0.22, N, 3000.0, 600.0, 0.34, 0.001, 0.08, 0.5], [0.0, 0.26, I, 90.0, 40.0, 0.36, 0.001, 0.1, 0.5]],
	&"door": [[0.0, 0.6, W, 110.0, 230.0, 0.14, 0.02, 0.0, 0.5], [0.55, 0.12, N, 2000.0, 2000.0, 0.18, 0.001, 0.04, 0.5]],
	&"valve": [[0.0, 0.05, S, 300.0, 320.0, 0.16, 0.002, 0.0, 0.5], [0.07, 0.06, S, 340.0, 360.0, 0.16, 0.002, 0.03, 0.5]],
	&"solved": [[0.0, 0.1, T, 523.0, 523.0, 0.24, 0.004, 0.0, 0.5], [0.1, 0.1, T, 659.0, 659.0, 0.24, 0.004, 0.0, 0.5], [0.2, 0.1, T, 784.0, 784.0, 0.24, 0.004, 0.0, 0.5], [0.3, 0.45, T, 1046.0, 1046.0, 0.24, 0.004, 0.2, 0.5]],
	&"slam": [[0.0, 0.45, N, 1500.0, 200.0, 0.4, 0.001, 0.15, 0.5], [0.0, 0.5, I, 70.0, 28.0, 0.5, 0.001, 0.2, 0.5]],
	&"roar": [[0.0, 0.9, W, 90.0, 55.0, 0.24, 0.05, 0.4, 0.5], [0.0, 0.9, N, 800.0, 300.0, 0.18, 0.05, 0.4, 0.5]],
	&"boss_down": [[0.0, 1.6, W, 160.0, 30.0, 0.26, 0.01, 0.7, 0.5], [0.0, 1.2, N, 2500.0, 200.0, 0.3, 0.01, 0.5, 0.5], [1.2, 0.8, T, 523.0, 1046.0, 0.16, 0.05, 0.3, 0.5]],
}

## Engine hum for the Crawler: a short seamless loop, pitched by speed at runtime.
const ENGINE_SECONDS := 0.5


static func build_all() -> Dictionary:
	var streams := {}
	for id in RECIPES:
		var tones: Array = RECIPES[id]
		var length := 0.0
		for tone: Array in tones:
			length = maxf(length, tone[0] + tone[1])
		var buf := ChipSynth.buffer(length + 0.02)
		var noise_seed := 1
		for tone: Array in tones:
			ChipSynth.add_tone(buf, tone[0], tone[1], tone[2], tone[3], tone[4], tone[5], tone[6], tone[7], tone[8], noise_seed)
			noise_seed += 7
		streams[id] = ChipSynth.to_stream(buf)
	return streams


## Ambient beds, one per region: seamless loops played quietly under the music.
## Each is a steady noise floor (so the loop point can't be heard) plus a few
## swells: wind gusts for the Dustway, lapping water and drips for the Reach.
const AMBIENCE_SECONDS := 6.0


static func build_ambience() -> Dictionary:
	var out := {}
	var wind := ChipSynth.buffer(AMBIENCE_SECONDS)
	ChipSynth.add_tone(wind, 0.0, AMBIENCE_SECONDS, N, 260.0, 260.0, 0.05, 0.0001, 0.0, 0.5, 3)
	for gust: Array in [[0.4, 2.2, 380.0, 620.0], [2.9, 1.8, 520.0, 300.0], [4.2, 1.6, 300.0, 480.0]]:
		ChipSynth.add_tone(wind, gust[0], gust[1], N, gust[2], gust[3], 0.06, gust[1] * 0.45, 0.0, 0.5, int(gust[2]))
	out[&"wind"] = ChipSynth.to_stream(wind, true)
	var water := ChipSynth.buffer(AMBIENCE_SECONDS)
	ChipSynth.add_tone(water, 0.0, AMBIENCE_SECONDS, N, 140.0, 140.0, 0.05, 0.0001, 0.0, 0.5, 5)
	for lap: Array in [[0.2, 1.4], [1.9, 1.2], [3.4, 1.5], [4.8, 1.0]]:
		ChipSynth.add_tone(water, lap[0], lap[1], N, 220.0, 120.0, 0.05, lap[1] * 0.4, 0.0, 0.5, int(lap[0] * 100) + 9)
	for drip: Array in [[0.9, 1400.0], [2.6, 1700.0], [4.1, 1250.0], [5.3, 1550.0]]:
		ChipSynth.add_tone(water, drip[0], 0.09, I, drip[1], drip[1] * 0.6, 0.06, 0.002, 0.03, 0.5)
	out[&"water"] = ChipSynth.to_stream(water, true)
	# A campfire: a low roar, and crackles and pops at random.
	var fire := ChipSynth.buffer(AMBIENCE_SECONDS)
	ChipSynth.add_tone(fire, 0.0, AMBIENCE_SECONDS, N, 170.0, 170.0, 0.04, 0.0001, 0.0, 0.5, 11)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var t := 0.05
	while t < AMBIENCE_SECONDS - 0.1:
		ChipSynth.add_tone(fire, t, rng.randf_range(0.015, 0.035), N, rng.randf_range(2500.0, 5200.0), 1400.0,
				rng.randf_range(0.04, 0.12), 0.001, 0.01, 0.5, int(t * 1000.0))
		t += rng.randf_range(0.07, 0.4)
	out[&"fire"] = ChipSynth.to_stream(fire, true)
	return out


static func build_engine() -> AudioStreamWAV:
	# Render past the loop length and cut, so the tones' release fade falls outside
	# the loop. Whole numbers of cycles fit the loop, so it repeats without a click.
	var render := ENGINE_SECONDS + 0.1
	var buf := ChipSynth.buffer(render)
	ChipSynth.add_tone(buf, 0.0, render, ChipSynth.Wave.SQUARE, 44.0, 44.0, 0.16, 0.0001, 0.0, 0.3)
	ChipSynth.add_tone(buf, 0.0, render, ChipSynth.Wave.TRIANGLE, 88.0, 88.0, 0.14, 0.0001, 0.0, 0.5)
	ChipSynth.add_tone(buf, 0.0, render, ChipSynth.Wave.NOISE, 400.0, 400.0, 0.05, 0.0001, 0.0, 0.5)
	buf.resize(int(ENGINE_SECONDS * ChipSynth.RATE))
	return ChipSynth.to_stream(buf, true)

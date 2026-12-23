class_name ChipSynth
## A tiny offline chiptune synthesizer. Renders tones into a float buffer
## (mono, RATE Hz), then converts the buffer to a 16-bit AudioStreamWAV.
## Used for every sound effect and music track in the game, so no audio files
## are needed.

const RATE := 16000

enum Wave { SQUARE, TRIANGLE, SAW, SINE, NOISE }


static func buffer(seconds: float) -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	buf.resize(int(seconds * RATE) + 1)
	buf.fill(0.0)
	return buf


static func midi_to_hz(note: float) -> float:
	return 440.0 * pow(2.0, (note - 69.0) / 12.0)


## Add one tone to `buf`.
## - `freq_end` != `freq` sweeps the pitch across the tone.
## - `decay` > 0 fades it exponentially (seconds per 1/e); otherwise it holds
##   and only the short release at the end fades it.
## - NOISE: `freq` sets how often the noise value changes (its "pitch").
static func add_tone(buf: PackedFloat32Array, start: float, length: float, wave: int,
		freq: float, freq_end: float, volume: float, attack: float = 0.004,
		decay: float = 0.0, duty: float = 0.5, noise_seed: int = 1) -> void:
	var first := int(start * RATE)
	var count := maxi(1, int(length * RATE))
	var last := mini(first + count, buf.size())
	if first >= last:
		return
	var attack_n := maxi(1, int(attack * RATE))
	var release_n := maxi(1, mini(int(0.012 * RATE), count >> 1))
	var decay_k := exp(-1.0 / (decay * RATE)) if decay > 0.0 else 1.0
	var env_decay := 1.0
	var phase := 0.0
	var noise_value := 0.0
	var state := ((noise_seed * 2654435761) & 0xFFFFFFFF) | 1
	var inv_count := 1.0 / count
	var sweep := freq_end - freq
	for i in range(first, last):
		var n := i - first
		var f := freq + sweep * n * inv_count
		phase += f / RATE
		var wrapped := false
		if phase >= 1.0:
			phase -= floorf(phase)
			wrapped = true
		var v := 0.0
		if wave == Wave.SQUARE:
			v = 1.0 if phase < duty else -1.0
		elif wave == Wave.TRIANGLE:
			v = 4.0 * absf(phase - 0.5) - 1.0
		elif wave == Wave.SAW:
			v = 2.0 * phase - 1.0
		elif wave == Wave.SINE:
			v = sin(TAU * phase)
		else:
			if wrapped or n == 0:
				# xorshift: cheap, deterministic noise
				state ^= (state << 13) & 0xFFFFFFFF
				state ^= state >> 17
				state ^= (state << 5) & 0xFFFFFFFF
				noise_value = float(state & 0xFFFF) / 32767.5 - 1.0
			v = noise_value
		var env := env_decay
		env_decay *= decay_k
		if n < attack_n:
			env *= float(n) / attack_n
		var remaining := count - n
		if remaining < release_n:
			env *= float(remaining) / release_n
		buf[i] += v * env * volume


static func to_stream(buf: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	return stream_from_bytes(to_bytes(buf), loop)


static func to_bytes(buf: PackedFloat32Array) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(buf.size() * 2)
	for i in buf.size():
		data.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32000.0))
	return data


static func stream_from_bytes(data: PackedByteArray, loop: bool = false) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = data.size() >> 1
	return wav

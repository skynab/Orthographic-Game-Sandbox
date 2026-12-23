extends Node
## One-shot sound effects from a small player pool, plus dialogue voice blips
## (a tiny synthesized square-wave beep, pitched per character). Music
## crossfades come later.

const POOL_SIZE := 8
const BLIP_RATE := 22050
const BLIP_SECONDS := 0.045
const BLIP_HZ := 520.0

## Count of blips played (handy for tests and debugging).
var blips_played := 0

var _players: Array[AudioStreamPlayer] = []
var _blip_player: AudioStreamPlayer


func _ready() -> void:
	for i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	_blip_player = AudioStreamPlayer.new()
	_blip_player.stream = _make_blip()
	_blip_player.volume_db = -10.0
	add_child(_blip_player)


func play_sfx(stream: AudioStream, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if stream == null:
		return
	for player in _players:
		if not player.playing:
			player.stream = stream
			player.volume_db = volume_db
			player.pitch_scale = pitch
			player.play()
			return


## A voice blip at `pitch` (1.0 = default). Each blip cuts off the previous one.
func play_blip(pitch: float = 1.0, volume_db: float = -10.0) -> void:
	_blip_player.pitch_scale = clampf(pitch, 0.25, 4.0)
	_blip_player.volume_db = volume_db
	_blip_player.play()
	blips_played += 1


func _make_blip() -> AudioStreamWAV:
	var length := int(BLIP_RATE * BLIP_SECONDS)
	var data := PackedByteArray()
	data.resize(length * 2)
	for i in length:
		var t := float(i) / BLIP_RATE
		var envelope := 1.0 - float(i) / length
		var square := 1.0 if fmod(t * BLIP_HZ, 1.0) < 0.5 else -1.0
		data.encode_s16(i * 2, int(square * envelope * envelope * 0.3 * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = BLIP_RATE
	wav.stereo = false
	wav.data = data
	return wav

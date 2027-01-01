extends Node
## Sons originais de pesca, com canais independentes para impactos e comandos.

const CUES := {
	"popper": preload("res://assets/audio/fishing_popper.wav"),
	"minnow": preload("res://assets/audio/fishing_minnow.wav"),
	"jigger": preload("res://assets/audio/fishing_jigger.wav"),
	"rune": preload("res://assets/audio/fishing_rune.wav"),
	"silk_veil": preload("res://assets/audio/fishing_silk_veil.wav"),
	"bright_rapids": preload("res://assets/audio/fishing_bright_rapids.wav"),
	"bronze_bell": preload("res://assets/audio/fishing_bronze_bell.wav"),
	"fake_bite": preload("res://assets/audio/fishing_fake_bite.wav"),
	"hook": preload("res://assets/audio/fishing_hook.wav"),
	"technique": preload("res://assets/audio/fishing_technique.wav"),
	"input": preload("res://assets/audio/fishing_input.wav"),
}

# Reutiliza as amostras da pesca em registros diferentes.
const VARIANTS := {
	"cast": "jigger",
	"approach": "minnow",
	"escape": "fake_bite",
	"error": "input",
}

var gain_db := 0.0
var _variation := RandomNumberGenerator.new()
var _channels: Array[AudioStreamPlayer] = []
var _next := 0
var _strain: AudioStreamWAV

func _ready() -> void:
	_variation.randomize()
	_strain = _rod_creak()
	for i in range(4):
		var channel := AudioStreamPlayer.new()
		add_child(channel)
		_channels.append(channel)

func play_cue(cue: String) -> void:
	var sample_id := str(VARIANTS.get(cue, cue))
	if _channels.is_empty() or (cue != "strain" and not CUES.has(sample_id)):
		return
	var channel := _channels[_next]
	_next = (_next + 1) % _channels.size()
	channel.stream = _strain if cue == "strain" else CUES[sample_id]
	var pitch := 1.0
	var level := -6.0
	match cue:
		"strain":
			level = -19.
		"input":
			level = -14.0
		"technique":
			level = -8.0
		"approach":
			level = -19.0
			pitch = 0.84
		"cast":
			level = -14.0
			pitch = 1.38
		"error":
			pitch = 0.57
			level = -8.0
		"escape":
			pitch = 0.70
	channel.volume_db = level + gain_db + _variation.randf_range(-0.7, 0.3)
	channel.pitch_scale = pitch * _variation.randf_range(0.97, 1.03)
	channel.play()

# Short dry stick-slip sound, generated once per audio bank.
func _rod_creak() -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.mix_rate = 22050
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	var bytes := PackedByteArray()
	var samples := 7200
	bytes.resize(samples*2)
	var angle := 0.
	for i in range(samples):
		var t := float(i)/samples
		angle += TAU * (212. - 108.*t + 17.*sin(22.*t)) / clip.mix_rate
		var friction := .16 + .84 * pow(absf(sin(21.*t+18.*t*t)),6.)
		var signal_value := sin(angle) + .44*sin(angle*2.08) + .13*_variation.randf_range(-1.,1.)
		bytes.encode_s16(2*i,int(15200.*signal_value*friction*sin(PI*t)))
	clip.data = bytes
	return clip

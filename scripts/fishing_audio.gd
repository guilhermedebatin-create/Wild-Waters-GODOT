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

var _channels: Array[AudioStreamPlayer] = []
var _next := 0

func _ready() -> void:
	for i in range(4):
		var channel := AudioStreamPlayer.new()
		add_child(channel)
		_channels.append(channel)

func play_cue(cue: String) -> void:
	if _channels.is_empty() or not CUES.has(cue):
		return
	var channel := _channels[_next]
	_next = (_next + 1) % _channels.size()
	channel.stream = CUES[cue]
	channel.volume_db = -11.0 if cue == "input" else (-7.0 if cue == "technique" else -5.0)
	channel.pitch_scale = 1.0
	channel.play()

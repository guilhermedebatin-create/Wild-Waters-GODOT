extends Node
## Short, original synthesized interface sounds. No external audio assets required.

var _players: Array[AudioStreamPlayer] = []
var _sounds: Dictionary = {}
var _next := 0
var _last_nav_ms := 0

func _ready() -> void:
	for i in range(4):
		var player := AudioStreamPlayer.new()
		player.volume_db = -18.0
		add_child(player)
		_players.append(player)
	var patterns := {
		"move": [[620.0, 0.045]],
		"open": [[392.0, 0.07], [523.25, 0.09]],
		"equip": [[523.25, 0.06], [659.25, 0.07], [783.99, 0.10]],
		"sell": [[659.25, 0.06], [783.99, 0.06], [1046.5, 0.13]],
		"ark": [[261.63, 0.10], [392.0, 0.10], [523.25, 0.16]],
		"error": [[220.0, 0.10], [174.61, 0.12]],
		"close": [[440.0, 0.06], [349.23, 0.07]]
	}
	for key in patterns:
		_sounds[key] = _synthesize(patterns[key])

func _synthesize(notes: Array) -> AudioStreamWAV:
	const RATE := 22050
	var samples := PackedByteArray()
	for note in notes:
		var frequency := float(note[0])
		var duration := float(note[1])
		var count := int(RATE * duration)
		var start := samples.size()
		samples.resize(start + count * 2)
		for i in range(count):
			var t := float(i) / RATE
			var envelope := minf(1.0, t / 0.006) * exp(-4.0 * t / duration)
			var phase := TAU * frequency * t
			var wave := sin(phase) * 0.66 + sin(phase * 2.01) * 0.20 + sin(phase * 3.02) * 0.07
			samples.encode_s16(start + i * 2, int(wave * envelope * 24000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = samples
	return stream

func play(kind: String) -> void:
	if not _sounds.has(kind) or _players.is_empty():
		return
	if kind == "move":
		var now := Time.get_ticks_msec()
		if now - _last_nav_ms < 90:
			return
		_last_nav_ms = now
	var player := _players[_next]
	_next = (_next + 1) % _players.size()
	player.stream = _sounds[kind]
	player.play()

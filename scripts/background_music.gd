extends AudioStreamPlayer
## Reprodutor reutilizável para a música de fundo do mapa.

@export_range(0.0, 8.0, 0.1, "suffix:s") var fade_in_seconds := 1.5
@export var loop_enabled := true

func _ready() -> void:
	if stream == null:
		return
	# A cópia mantém a configuração de repetição local a este reprodutor.
	if stream is AudioStreamMP3:
		var track := stream.duplicate() as AudioStreamMP3
		track.loop = loop_enabled
		stream = track
	elif stream is AudioStreamOggVorbis:
		var track := stream.duplicate() as AudioStreamOggVorbis
		track.loop = loop_enabled
		stream = track
	var target_db := volume_db
	if fade_in_seconds > 0.0:
		volume_db = -60.0
	play()
	if fade_in_seconds > 0.0:
		create_tween().tween_property(self, "volume_db", target_db, fade_in_seconds)

extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var failures := 0
	var scene := load("res://scenes/audio/BackgroundMusic.tscn") as PackedScene
	if scene == null:
		push_error("Cena de música indisponível")
		quit(1)
		return
	var music := scene.instantiate() as AudioStreamPlayer
	root.add_child(music)
	await process_frame
	if not music.playing:
		push_error("Música não iniciou")
		failures += 1
	if not (music.stream is AudioStreamMP3 and (music.stream as AudioStreamMP3).loop):
		push_error("Repetição desativada")
		failures += 1
	if AudioServer.get_bus_index(music.bus) < 1:
		push_error("Bus Music indisponível")
		failures += 1
	music.stop()
	music.queue_free()
	await process_frame
	if failures == 0:
		print("Background music tests passed")
	quit(1 if failures else 0)

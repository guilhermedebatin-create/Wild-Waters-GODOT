extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene := (load("res://scenes/CanyonSlice.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	var menu = scene.get_node("DeveloperMenu")
	if menu == null:
		push_error("Painel não encontrado")
		quit(1)
		return
	menu._set_open(true)
	var bridge = menu.game
	bridge._dev_set_setting("wave_amp", 0.12)
	bridge._dev_set_setting("phase", 3)
	bridge._dev_set_setting("music_db", -18.0)
	bridge._dev_set_setting("watercolor_wash_strength", 0.3)
	var ok: bool = paused and absf(float(bridge._dev_get_setting("wave_amp")) - 0.12) < 0.001
	ok = ok and int(bridge._dev_get_setting("phase")) == 3
	ok = ok and absf(float(bridge._dev_get_setting("music_db")) + 18.0) < 0.01
	menu._reset_settings()
	menu._set_open(false)
	ok = ok and not paused
	scene.queue_free()
	await process_frame
	if ok:
		print("Developer menu tests passed")
	else:
		push_error("Falha nos controles do painel")
	quit(0 if ok else 1)

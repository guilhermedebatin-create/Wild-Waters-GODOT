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
	var weather = scene.get_node("WeatherController")
	var climate_control = menu._controls["weather"] as OptionButton
	climate_control.item_selected.emit(2)
	var weather_ok: bool = weather.get_weather() == 2 and not weather.automatic
	weather_ok = weather_ok and scene.get_node("WindTrails").visible and not weather.rain.emitting
	weather_ok = weather_ok and not (menu._controls["weather_auto"] as CheckButton).button_pressed
	bridge._dev_set_setting("wind_strength", 0.35)
	weather_ok = weather_ok and absf(float(bridge._dev_get_setting("wind_strength")) - 0.35) < 0.001
	bridge._dev_set_setting("weather", 1)
	weather_ok = weather_ok and weather.rain.emitting and scene._weather_idx == 1
	bridge._dev_set_setting("weather", 3)
	weather_ok = weather_ok and not weather.rain.emitting and scene._weather_idx == 2
	bridge._dev_set_setting("weather_auto", true)
	weather_ok = weather_ok and weather.automatic and not weather.timer.is_stopped()
	var ok: bool = weather_ok and paused and absf(float(bridge._dev_get_setting("wave_amp")) - 0.12) < 0.001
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

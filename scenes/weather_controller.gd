extends Node

@export_range(5.0, 600.0, 1.0) var min_duration := 45.0
@export_range(5.0, 600.0, 1.0) var max_duration := 120.0

@onready var rain: GPUParticles3D = get_node("../Rain")
const WindTrails := preload("res://scripts/dynamic_wind_trails.gd")
@onready var wind: WindTrails = get_node("../WindTrails")

var rng := RandomNumberGenerator.new()
var timer := Timer.new()

enum Weather { CLEAR, RAIN, WIND, ETHER }
const GAME_WEATHER := [0, 1, 0, 2]
var automatic := true
var wind_strength := 1.0

func _ready() -> void:
	add_child(timer)
	timer.one_shot = true
	timer.timeout.connect(_choose_weather)
	rng.randomize()
	call_deferred("_prepare_atmosphere")
	call_deferred("_build_lake_life")
	rain.emitting = false
	call_deferred("_choose_weather")

func _choose_weather() -> void:
	if not automatic: return
	# A chuva de éter continua reservada aos eventos e à seleção manual.
	set_weather(rng.randi_range(Weather.CLEAR, Weather.WIND), false)
	timer.start(rng.randf_range(minf(min_duration, max_duration), maxf(min_duration, max_duration)))

func get_weather() -> int:
	return _atmo_state

func set_weather(state: int, manual: bool = true) -> void:
	_atmo_state = clampi(state, Weather.CLEAR, Weather.ETHER)
	rain.emitting = _atmo_state == Weather.RAIN
	if manual:
		set_automatic(false)
	var map := get_parent()
	if map.has_method("_apply_weather"):
		map.call("_apply_weather", GAME_WEATHER[_atmo_state])
	if manual:
		# O painel pode estar pausando a árvore. Atualiza a prévia imediatamente.
		_rain_mix = 1.0 if _atmo_state == Weather.RAIN else 0.0
		_wind_mix = 1.0 if _atmo_state == Weather.WIND else 0.0
		_refresh_preview()

func sync_game_weather(index: int) -> void:
	if GAME_WEATHER[_atmo_state] == index: return
	_atmo_state = Weather.ETHER if index == 2 else (Weather.RAIN if index == 1 else Weather.CLEAR)
	rain.emitting = _atmo_state == Weather.RAIN

func set_automatic(value: bool) -> void:
	automatic = value
	if not is_inside_tree() or not timer.is_inside_tree(): return
	if value:
		timer.start(rng.randf_range(minf(min_duration, max_duration), maxf(min_duration, max_duration)))
	else:
		timer.stop()

func set_wind_strength(value: float) -> void:
	wind_strength = clampf(value, 0.0, 1.0)
	_refresh_preview()

func _refresh_preview() -> void:
	wind.set_strength(_wind_mix * wind_strength)
	_blend_sky()
	_blend_audio()
	
@export_range(0.2, 30.0, 0.1) var transition_seconds := 6.0
var _atmo_state := 0
var _rain_mix := 0.0
var _wind_mix := 0.0
var _root: Node
var _world_env: WorldEnvironment
var _rain_audio: AudioStreamPlayer
var _wind_audio: AudioStreamPlayer
func _prepare_atmosphere() -> void:
	_root = get_parent()
	_world_env = _root.get("_world_env") as WorldEnvironment
	_rain_audio = _root.get("_amb_rain") as AudioStreamPlayer
	for child in _root.get_children():
		var player := child as AudioStreamPlayer
		if player != null and player.stream != null and player.stream.resource_path.ends_with("/wind.ogg"):
			_wind_audio = player
			break

func _process(delta: float) -> void:
	var step := delta / maxf(transition_seconds, 0.1)
	_rain_mix = move_toward(_rain_mix, 1.0 if _atmo_state == 1 else 0.0, step)
	_wind_mix = move_toward(_wind_mix, 1.0 if _atmo_state == 2 else 0.0, step)
	wind.set_strength(_wind_mix * wind_strength)
	_blend_sky()
	_blend_audio()
	_update_lake_life(delta)

func _blend_sky() -> void:
	if _root == null or _world_env == null or _world_env.environment == null or _world_env.environment.sky == null:
		return
	var mat := _world_env.environment.sky.sky_material as ShaderMaterial
	if mat == null:
		return
	var light: Array = _root.get("_light_state")
	if light.size() < 2:
		return
	var top: Color = light[0]
	var horizon: Color = light[1]
	top = top.lerp(Color("485873"), _rain_mix * 0.5).lerp(Color("b99375"), _wind_mix * 0.25)
	horizon = horizon.lerp(Color("8999a6"), _rain_mix * 0.45).lerp(Color("d4ad82"), _wind_mix * 0.32)
	mat.set_shader_parameter("sky_top", top)
	mat.set_shader_parameter("sky_horizon", horizon)

func _blend_audio() -> void:
	if is_instance_valid(_rain_audio):
		_rain_audio.stream_paused = false
		_rain_audio.volume_db = linear_to_db(lerpf(db_to_linear(-60.0), db_to_linear(-11.0), _rain_mix))
	if is_instance_valid(_wind_audio):
		_wind_audio.volume_db = lerpf(-16.0, -9.0, _wind_mix)
var _birds: Array[Node3D] = []
var _bird_time := 0.0
var _wet := 0.0
var _damp_mat: StandardMaterial3D
var _puddle_mat: StandardMaterial3D

func _build_lake_life() -> void:
	var land := get_parent()
	var flock := Node3D.new()
	flock.name = "LakeBirds"
	land.add_child(flock)
	var feather := StandardMaterial3D.new()
	feather.albedo_color = Color(0.85, 0.84, 0.75)
	for i in range(4):
		var bird := Node3D.new()
		bird.name = "Bird" + str(i)
		flock.add_child(bird)
		_birds.append(bird)
		var body := MeshInstance3D.new()
		var shape := SphereMesh.new()
		shape.radius = 0.18
		shape.height = 0.36
		body.mesh = shape
		body.scale = Vector3(1.0, 0.75, 1.8)
		body.material_override = feather
		bird.add_child(body)
		for side in [-1, 1]:
			var pivot := Node3D.new()
			pivot.position.x = 0.15 * side
			bird.add_child(pivot)
			var wing := MeshInstance3D.new()
			var wing_mesh := BoxMesh.new()
			wing_mesh.size = Vector3(0.65, 0.05, 0.26)
			wing.mesh = wing_mesh
			wing.position.x = 0.32 * side
			wing.material_override = feather
			pivot.add_child(wing)
	_build_wet_ground(land)
	
func _update_lake_life(delta: float) -> void:
	_bird_time += delta
	for i in range(_birds.size()):
		var a := _bird_time * 0.24 + float(i) * TAU / 4.0
		var bird: Node3D = _birds[i]
		bird.position = Vector3(-26.46 + cos(a) * 9.0, 6.5 + sin(a * 2.0) * 0.35, sin(a) * 6.0)
		bird.rotation.y = -a
		var flap := sin(_bird_time * 7.0 + float(i)) * 0.45
		bird.get_child(1).rotation.z = -flap
		bird.get_child(2).rotation.z = flap
	_wet = move_toward(_wet, 1.0 if _atmo_state == 1 else 0.0, delta / (18.0 if _atmo_state == 1 else 100.0))
	if _damp_mat != null:
		_damp_mat.albedo_color.a = _wet * 0.35
		_puddle_mat.albedo_color.a = _wet * 0.62
		
func _build_wet_ground(land: Node) -> void:
	if not land.has_method("_terrain_height"):
		return
	var wet_root := Node3D.new()
	wet_root.name = "WetGround"
	land.add_child(wet_root)
	_damp_mat = StandardMaterial3D.new()
	_damp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_damp_mat.albedo_color = Color(0.28, 0.20, 0.14, 0.0)
	_damp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_puddle_mat = StandardMaterial3D.new()
	_puddle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_puddle_mat.albedo_color = Color(0.28, 0.38, 0.40, 0.0)
	_puddle_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var disk := CylinderMesh.new()
	disk.top_radius = 1.0
	disk.bottom_radius = 1.0
	disk.height = 0.01
	disk.radial_segments = 16
	for i in range(48):
		var x := 6.0 + float(i % 8) * 3.4 + sin(float(i) * 1.3) * 0.5
		var z: float = -12.0 + floor(float(i) / 8.0) * 4.8 + cos(float(i) * 2.1) * 0.5
		var y: float = land.call("_terrain_height", x, z)
		if y < 0.1 or y > 4.0:
			continue
		var dx: float = land.call("_terrain_height", x + 0.7, z)
		var dz: float = land.call("_terrain_height", x, z + 0.7)
		if absf(dx - y) > 0.12 or absf(dz - y) > 0.12:
			continue
		for layer in range(2):
			var patch := MeshInstance3D.new()
			patch.mesh = disk
			patch.position = Vector3(x, y + 0.08 + float(layer) * 0.015, z)
			patch.scale = Vector3(1.2, 1.0, 0.8) if layer == 0 else Vector3(0.6, 1.0, 0.38)
			patch.rotation.y = float(i) * 1.7
			patch.material_override = _damp_mat if layer == 0 else _puddle_mat
			wet_root.add_child(patch)

extends RefCounted
## Liga o painel aos sistemas do mapa sem depender da interface visual.

const WATER_DEFAULTS := {
	"wave_amp": 0.048, "wave_speed": 1.15, "caustic_strength": 0.20,
	"foam_depth": 0.13, "depth_distance": 4.2,
}
const OUTLINE_DEFAULTS := {"edge_strength": 0.62, "outline_thickness": 0.85}
const PAINT_KEYS := [
	"watercolor_wash_strength", "watercolor_paper_strength",
	"pigment_edge_strength", "hatch_strength",
]

var scene: Variant
var _paint_materials: Dictionary = {}

func _init(map: Node) -> void:
	scene = map

func _shader_value(mat: ShaderMaterial, key: String, fallback: float) -> float:
	if mat == null:
		return fallback
	var value = mat.get_shader_parameter(key)
	return float(value) if value != null else fallback

func _bus_index(bus: StringName) -> int:
	return AudioServer.get_bus_index(bus)

func _dev_get_setting(key: String) -> Variant:
	match key:
		"phase": return scene._phase_idx
		"weather": return scene._get_climate()
		"weather_auto": return bool(scene._weather_controller.get("automatic")) if is_instance_valid(scene._weather_controller) else false
		"wind_strength": return float(scene._weather_controller.get("wind_strength")) if is_instance_valid(scene._weather_controller) else 1.0
		"fog": return scene._world_env.environment.fog_density
		"sun": return scene._sun.light_energy
		"exposure": return scene._world_env.environment.tonemap_exposure
		"time_scale": return Engine.time_scale
		"outline": return scene._outline_enabled
		"ps1": return scene._ps1_mode
		"fov": return scene._cam.fov
		"camera_distance": return scene._cam_dist
		"music_db", "master_db":
			var bus := _bus_index(&"Music" if key == "music_db" else &"Master")
			return AudioServer.get_bus_volume_db(bus) if bus >= 0 else 0.0
		"music_mute":
			var bus := _bus_index(&"Music")
			return AudioServer.is_bus_mute(bus) if bus >= 0 else false
	if key in PAINT_KEYS:
		return scene.get(key)
	if WATER_DEFAULTS.has(key):
		return _shader_value(scene._water_mat, key, WATER_DEFAULTS[key])
	if OUTLINE_DEFAULTS.has(key):
		return _shader_value(scene._outline_mat, key, OUTLINE_DEFAULTS[key])
	return null

func _dev_set_setting(key: String, value: Variant) -> void:
	match key:
		"phase": scene._apply_time_phase(int(value)); return
		"weather":
			scene._set_climate(int(value))
			_refresh_weather_preview()
			return
		"weather_auto":
			if is_instance_valid(scene._weather_controller):
				scene._weather_controller.call("set_automatic", bool(value))
			return
		"wind_strength":
			if is_instance_valid(scene._weather_controller):
				scene._weather_controller.call("set_wind_strength", float(value))
			return
		"fog": scene._world_env.environment.fog_density = float(value); return
		"sun": scene._sun.light_energy = float(value); return
		"exposure": scene._world_env.environment.tonemap_exposure = float(value); return
		"time_scale": Engine.time_scale = float(value); return
		"outline":
			scene._outline_enabled = bool(value)
			scene._outline_quad.visible = bool(value)
			return
		"ps1":
			if scene._ps1_mode != bool(value):
				scene._toggle_visual_mode()
			return
		"fov": scene._cam.fov = float(value); return
		"camera_distance": scene._cam_dist = float(value); return
		"music_db", "master_db", "music_mute":
			var bus := _bus_index(&"Master" if key == "master_db" else &"Music")
			if bus >= 0:
				if key == "music_mute":
					AudioServer.set_bus_mute(bus, bool(value))
				else:
					AudioServer.set_bus_volume_db(bus, float(value))
			return
	if WATER_DEFAULTS.has(key):
		scene._water_mat.set_shader_parameter(key, float(value))
		if key == "wave_amp":
			scene._wave_amp = float(value)
		elif key == "wave_speed":
			scene._wave_speed = float(value)
		return
	if OUTLINE_DEFAULTS.has(key):
		scene._outline_mat.set_shader_parameter(key, float(value))
		return
	if key in PAINT_KEYS:
		scene.set(key, float(value))
		_apply_paint(key, float(value))

func _refresh_weather_preview() -> void:
	if scene._world_env != null and scene._sun != null:
		scene._fade = 1.0
		scene._update_atmosphere(0.0)
	if is_instance_valid(scene._weather_controller):
		scene._weather_controller.call("_refresh_preview")

func _apply_paint(key: String, value: float) -> void:
	if _paint_materials.is_empty():
		for node in scene.find_children("*", "MeshInstance3D", true, false):
			var mesh_node := node as MeshInstance3D
			if mesh_node.mesh == null:
				continue
			for surface in range(mesh_node.mesh.get_surface_count()):
				var mat := mesh_node.get_active_material(surface) as ShaderMaterial
				if mat != null and mat.shader == scene._toon_shader:
					_paint_materials[mat.get_instance_id()] = mat
	for id in _paint_materials:
		var mat: ShaderMaterial = _paint_materials[id]
		if is_instance_valid(mat):
			mat.set_shader_parameter(key, value)

func _dev_action(key: String) -> void:
	match key:
		"ripple":
			if scene._player != null:
				var p: Vector3 = scene._player.pos
				scene._trigger_water_ripple(Vector2(p.x - 2.0, p.z))
		"free_camera":
			if scene._fishing != null:
				scene._fishing.cancel_fishing()
			scene._free_cam_mode = not scene._free_cam_mode
			if not scene._free_cam_mode:
				scene._cam_dist = 10.2
				scene._cam_pitch = deg_to_rad(26.0)
		"overview":
			scene._free_cam_mode = true
			scene._apply_camera_preset(0)
			scene._cam_target = Vector3(-22, 1.0, 0)
			scene._cam_dist = 65.0
		"sonar":
			if scene._fishing != null:
				scene._fishing.sonar_enabled = not scene._fishing.sonar_enabled
		"cancel_fishing":
			if scene._fishing != null:
				scene._fishing.cancel_fishing()
		"turbo":
			if scene._boat_ctrl != null:
				scene._boat_ctrl.turbo_unlocked = true
				scene._boat_ctrl.set_turbo_mode(true)
				scene._save_progress()
		"golem_reset":
			if scene._lake_props != null:
				scene._lake_props.reset_golem()
				scene._cinematic_active = false
				if scene._fishing != null:
					scene._fishing.set_world_conditions(scene._phase_idx, false, scene._weather_idx)
					scene._fishing.campaign_flags["golem_awake"] = false
				scene._save_progress()
		"splash_sound":
			var stream: AudioStream = scene._load_audio_opt("splash_big.ogg")
			if stream != null:
				var player := AudioStreamPlayer.new()
				player.process_mode = Node.PROCESS_MODE_ALWAYS
				player.stream = stream
				player.volume_db = -10.0
				scene.add_child(player)
				player.finished.connect(player.queue_free)
				player.play()

func _dev_status() -> String:
	var p: Vector3 = scene._player.pos if scene._player != null else Vector3.ZERO
	var state := "—"
	if scene._fishing != null:
		state = str(scene._fishing.current_state)
	return "%d FPS   ·   X %.1f  Y %.1f  Z %.1f   ·   Pesca %s" % [Engine.get_frames_per_second(), p.x, p.y, p.z, state]

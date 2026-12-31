@tool
extends RefCounted
## Iluminação, céu e reflexos do clima.

static func create(parent: Node3D) -> Dictionary:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = preload("res://shaders/oasis_sky.gdshader")
	sky_mat.set_shader_parameter("sky_top", Color(0.22, 0.50, 0.84))
	sky_mat.set_shader_parameter("sky_horizon", Color(0.86, 0.85, 0.78))
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.40, 0.44, 0.74)
	env.ambient_light_energy = 0.36
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.94
	env.ssao_enabled = false
	env.glow_enabled = true
	env.glow_intensity = 0.22
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.50
	env.fog_enabled = true
	env.fog_light_color = Color(0.76, 0.82, 0.88)
	env.fog_density = 0.0028
	env.fog_aerial_perspective = 0.12
	world_env.environment = env
	parent.add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.shadow_blur = 1.4
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 2.4
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_max_distance = 58.0
	sun.light_energy = 1.05
	sun.light_color = Color(1.0, 0.92, 0.78)
	sun.rotation_degrees = Vector3(-45.0, 220.0, 0.0)
	parent.add_child(sun)
	sky_mat.set_shader_parameter("sun_direction", sun.global_basis.z.normalized())

	return {"world_env": world_env, "sun": sun}

static func apply(world_env: WorldEnvironment, sun: DirectionalLight3D, water_mat: ShaderMaterial, phase_idx: int, weather_idx: int) -> void:
	if world_env == null or sun == null:
		return
	var env := world_env.environment
	var sky_mat := env.sky.sky_material as ShaderMaterial
	var sky_top := Color(0.22, 0.50, 0.84)
	var sky_horizon := Color(0.86, 0.85, 0.78)
	if phase_idx == 0: # Amanhecer
		sun.light_color = Color(1.0, 0.80, 0.72)
		sun.light_energy = 0.82
		sun.rotation_degrees = Vector3(-22.0, 205.0, 0.0)
		env.ambient_light_color = Color(0.46, 0.42, 0.68)
		env.ambient_light_energy = 0.36
		env.fog_light_color = Color(0.84, 0.68, 0.70)
		sky_top = Color(0.24, 0.34, 0.68)
		sky_horizon = Color(0.94, 0.72, 0.68)
	elif phase_idx == 1: # Dia Dourado
		sun.light_color = Color(1.0, 0.96, 0.88)
		sun.light_energy = 0.98
		sun.rotation_degrees = Vector3(-45.0, 220.0, 0.0)
		env.ambient_light_color = Color(0.40, 0.44, 0.74)
		env.ambient_light_energy = 0.36
		env.fog_light_color = Color(0.76, 0.82, 0.88)
		sky_top = Color(0.22, 0.50, 0.84)
		sky_horizon = Color(0.86, 0.85, 0.78)
	elif phase_idx == 2: # Entardecer WA3
		sun.light_color = Color(1.0, 0.68, 0.42)
		sun.light_energy = 0.90
		sun.rotation_degrees = Vector3(-19.0, 240.0, 0.0)
		env.ambient_light_color = Color(0.44, 0.32, 0.62)
		env.ambient_light_energy = 0.34
		env.fog_light_color = Color(0.82, 0.58, 0.52)
		sky_top = Color(0.24, 0.22, 0.48)
		sky_horizon = Color(0.90, 0.58, 0.42)
	else: # Noite na Fronteira
		sun.light_color = Color(0.55, 0.68, 0.98)
		sun.light_energy = 0.32
		sun.rotation_degrees = Vector3(-19.0, 200.0, 0.0)
		env.ambient_light_color = Color(0.22, 0.26, 0.48)
		env.ambient_light_energy = 0.30
		env.fog_light_color = Color(0.12, 0.16, 0.28)
		sky_top = Color(0.05, 0.08, 0.18)
		sky_horizon = Color(0.14, 0.20, 0.36)

	# Modulação de clima dinâmico (Sol / Chuva / Chuva de Éter)
	env.fog_density = 0.0028
	if weather_idx == 1: # Chuva
		sun.light_energy *= 0.65
		env.fog_light_color = env.fog_light_color.lerp(Color(0.46, 0.52, 0.60), 0.58)
		env.fog_density = 0.0075
		sky_top = sky_top.lerp(Color(0.26, 0.32, 0.42), 0.55)
	elif weather_idx == 2: # Chuva de Éter
		sun.light_energy *= 0.78
		env.fog_light_color = env.fog_light_color.lerp(Color(0.28, 0.66, 0.74), 0.52)
		env.fog_density = 0.0068
		sky_top = sky_top.lerp(Color(0.14, 0.34, 0.56), 0.55)

	var celestial_dir := sun.global_basis.z.normalized()
	var is_night := phase_idx == 3
	var moon_dir := celestial_dir if is_night else Vector3(-celestial_dir.x, 0.22, -celestial_dir.z).normalized()
	sky_mat.set_shader_parameter("sky_top", sky_top)
	sky_mat.set_shader_parameter("sky_horizon", sky_horizon)
	sky_mat.set_shader_parameter("sun_direction", celestial_dir)
	sky_mat.set_shader_parameter("moon_direction", moon_dir)
	sky_mat.set_shader_parameter("sun_visibility", 0.0 if is_night else (0.50 if weather_idx != 0 else 1.0))
	sky_mat.set_shader_parameter("moon_visibility", 1.0 if is_night else (0.30 if phase_idx == 1 else 0.0))
	sky_mat.set_shader_parameter("night_factor", 1.0 if is_night else 0.0)
	sky_mat.set_shader_parameter("cloud_amount", 0.82 if weather_idx != 0 else 0.32)

	if water_mat != null:
		water_mat.set_shader_parameter("rain_intensity", 1.0 if weather_idx > 0 else 0.0)
		water_mat.set_shader_parameter("sky_reflect_top", Color(sky_top.r, sky_top.g, sky_top.b, 1.0))
		water_mat.set_shader_parameter("sky_reflect_horizon", Color(sky_horizon.r, sky_horizon.g, sky_horizon.b, 1.0))

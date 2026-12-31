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
	sky.radiance_size = Sky.RADIANCE_SIZE_64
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
	env.fog_aerial_perspective = 0.18
	env.fog_sky_affect = 0.08
	world_env.environment = env
	parent.add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.shadow_blur = 1.4
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 2.4
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_max_distance = 94.0
	sun.light_energy = 1.05
	sun.light_color = Color(1.0, 0.92, 0.78)
	sun.rotation_degrees = Vector3(-45.0, 220.0, 0.0)
	parent.add_child(sun)
	sky_mat.set_shader_parameter("sun_direction", sun.global_basis.z.normalized())

	return {"world_env": world_env, "sun": sun}

# Céu, horizonte, luz, ambiente, névoa, energia, elevação, azimute, lampiões, luar.
const KEYS := [
	["7696c6","ffcc9a","ffbf87","b3a1bb","cfa6ad",0.91,24.,139.,.86,0.],
	["78aada","cde1ec","fff1d2","b4c2da","acb7d2",1.12,52.,166.,.12,0.],
	["739fd0","f6ddba","ffdfae","c2b6ce","b9acc7",1.08,46.,219.,.17,0.],
	["766d9f","ffa26e","ffac67","b896b2","cd928b",.98,23.,249.,.98,0.],
	["172951","52638d","afcaff","8295c5","6579aa",.48,37.,198.,1.72,1.]
]

static func sample(clock: float, weather: int) -> Array:
	var idx := floori(clock) % 5
	var k := smoothstep(0.,1.,clock-floorf(clock))
	var a: Array = KEYS[idx]
	var b: Array = KEYS[(idx+1)%5]
	var v := []
	for i in 5:
		v.append(Color(a[i]).lerp(Color(b[i]),k))
	for i in range(5,10):
		v.append(lerpf(a[i],b[i],k))
	v.append(.0036)
	v.append(.61)
	v.append(1.)
	if weather != 0:
		var rain := weather == 1
		v[0] = v[0].lerp(Color("485873") if rain else Color("295b88"),.55)
		v[1] = v[1].lerp(v[0],.56)
		v[4] = v[4].lerp(Color("79879c") if rain else Color("51adbe"),.52)
		v[5] *= .65 if rain else .78
		v[10] = .0075 if rain else .0068
		v[11] = .88
		v[12] = .26
	return v

static func apply(env: Environment, sun: DirectionalLight3D, water: ShaderMaterial, v: Array, fill: float, haze: float, drift: float) -> void:
	sun.light_color = v[2]
	sun.light_energy = v[5]
	sun.rotation_degrees = Vector3(-v[6],v[7],0)
	env.ambient_light_color = v[3]
	env.ambient_light_energy = fill * lerpf(.48,.62,v[9])
	env.fog_light_color = v[4]
	env.fog_density = haze*v[10]
	var sky := env.sky.sky_material as ShaderMaterial
	var dir := sun.global_basis.z.normalized()
	sky.set_shader_parameter("sky_top",v[0])
	sky.set_shader_parameter("sky_horizon",v[1])
	sky.set_shader_parameter("sun_direction",dir)
	sky.set_shader_parameter("moon_direction",dir)
	sky.set_shader_parameter("sun_visibility",v[12]*(1.-smoothstep(.0,.48,v[9])))
	sky.set_shader_parameter("moon_visibility",v[12]*smoothstep(.48,.92,v[9]))
	sky.set_shader_parameter("night_factor",v[9])
	sky.set_shader_parameter("cloud_amount",v[11])
	sky.set_shader_parameter("drift",drift)
	if water:
		water.set_shader_parameter("sky_reflect_top",v[0])
		water.set_shader_parameter("sky_reflect_horizon",v[1])
		water.set_shader_parameter("rain_intensity",1.-smoothstep(.26,1.,v[12]))

shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// Água estilizada Wild Waters PC (Forward+): ondas Gerstner + refração + absorção + espuma + luz calibrada
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;

uniform vec4 shallow_color : source_color = vec4(0.16, 0.68, 0.66, 0.58);
uniform vec4 deep_color : source_color = vec4(0.04, 0.22, 0.38, 0.95);
uniform vec4 foam_color : source_color = vec4(0.93, 0.95, 0.90, 0.92);

uniform float depth_distance : hint_range(0.5, 10.0) = 2.8;
uniform float foam_depth : hint_range(0.05, 1.5) = 0.45;
uniform float refraction_strength : hint_range(0.0, 0.06) = 0.016;
uniform float wave_amp : hint_range(0.0, 0.25) = 0.048;
uniform float wave_speed : hint_range(0.2, 3.0) = 1.15;
uniform float caustic_strength : hint_range(0.0, 0.6) = 0.26;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.2);
	return fract(p.x * p.y);
}

float ripple_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * wave_speed;

	vec2 d1 = normalize(vec2(0.85, 0.52));
	vec2 d2 = normalize(vec2(-0.62, 0.78));
	vec2 d3 = normalize(vec2(0.20, -0.98));

	float p1 = dot(wp.xz, d1) * 0.72 + t * 1.4;
	float p2 = dot(wp.xz, d2) * 1.15 - t * 1.8;
	float p3 = dot(wp.xz, d3) * 1.85 + t * 2.3;

	float h = sin(p1) * wave_amp
		+ sin(p2) * (wave_amp * 0.55)
		+ sin(p3) * (wave_amp * 0.30);

	VERTEX.y += h;

	vec2 slope = cos(p1) * d1 * (wave_amp * 0.72)
		+ cos(p2) * d2 * (wave_amp * 0.55 * 1.15)
		+ cos(p3) * d3 * (wave_amp * 0.30 * 1.85);
	NORMAL = normalize(vec3(-slope.x, 1.0, -slope.y));
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME * 0.45;
	float r1 = ripple_noise(v_world_pos.xz * 1.45 + vec2(t, t * 0.65));
	float r2 = ripple_noise(v_world_pos.xz * 2.75 - vec2(t * 0.85, -t * 0.55));
	vec2 ripple_offset = vec2(r1 - 0.5, r2 - 0.5);

	float raw_depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	float water_depth = depth_distance;
	if (raw_depth > 0.00001) {
		vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_depth);
		vec4 bg_view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
		bg_view.xyz /= bg_view.w;
		vec4 bg_world = INV_VIEW_MATRIX * vec4(bg_view.xyz, 1.0);
		water_depth = max(0.0, v_world_pos.y - bg_world.y);
	}

	float depth_k = clamp(1.0 - exp(-water_depth / max(depth_distance, 0.1)), 0.0, 1.0);
	vec2 refr_uv = clamp(SCREEN_UV + ripple_offset * refraction_strength * clamp(water_depth, 0.1, 1.2), vec2(0.002), vec2(0.998));
	vec3 refr_bg = textureLod(screen_tex, refr_uv, 0.0).rgb;

	vec3 water_tint = mix(shallow_color.rgb, deep_color.rgb, depth_k);
	float opacity = mix(shallow_color.a, deep_color.a, depth_k);

	// Cáusticas estilizadas visíveis no raso
	float caus_a = sin(v_world_pos.x * 2.4 + r1 * 4.2 + t * 2.0);
	float caus_b = sin(v_world_pos.z * 2.6 + r2 * 4.2 - t * 1.7);
	float caustics = smoothstep(0.55, 0.92, abs(caus_a * caus_b));
	vec3 shallow_lit = refr_bg + vec3(0.32, 0.78, 0.74) * caustics * caustic_strength * (1.0 - depth_k);

	vec3 col = mix(shallow_lit, water_tint, opacity);

	// Espuma estilizada nas margens, píer, pilares e barco
	float shore_wave = sin(water_depth * 18.0 - TIME * 2.8 + r1 * 3.0) * 0.5 + 0.5;
	float foam_band = 1.0 - smoothstep(foam_depth * 0.22, foam_depth, water_depth);
	float foam_ring = step(0.58, shore_wave) * (1.0 - smoothstep(foam_depth * 0.55, foam_depth * 1.30, water_depth)) * 0.60;
	float foam_mask = clamp(max(foam_band * (0.76 + 0.24 * r2), foam_ring), 0.0, 1.0);

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.6);
	col = mix(col, vec3(0.45, 0.72, 0.80), fresnel * 0.22);
	col = mix(col, foam_color.rgb, foam_mask * foam_color.a);

	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = 1.0;
}

void light() {
	// Luz controlada igual ao wa_toon (sem multiplicar por PI) para manter o turquesa/cobalto vivo!
	vec3 norm_light = LIGHT_COLOR / 3.14159;
	float ndl = max(dot(NORMAL, LIGHT), 0.0);
	float sky_wrap = 0.48 + 0.52 * smoothstep(0.05, 0.55, ndl * ATTENUATION);
	DIFFUSE_LIGHT += norm_light * sky_wrap * 0.72;

	vec3 h_vec = normalize(LIGHT + VIEW);
	float spec = smoothstep(0.96, 0.985, dot(NORMAL, h_vec)) * ATTENUATION;
	SPECULAR_LIGHT += norm_light * vec3(1.0, 0.95, 0.82) * spec * 0.35;
}

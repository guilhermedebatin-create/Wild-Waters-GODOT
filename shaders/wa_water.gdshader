shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

// Água cristalina no raso e cobalto no fundo sem mancha leitosa (Godot 4.8 Forward+)
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;

uniform vec4 shallow_color : source_color = vec4(0.10, 0.68, 0.72, 0.24);
uniform vec4 deep_color : source_color = vec4(0.04, 0.25, 0.46, 0.92);
uniform vec4 foam_color : source_color = vec4(0.92, 0.96, 0.95, 0.85);

uniform float depth_distance : hint_range(0.5, 10.0) = 4.2;
uniform float foam_depth : hint_range(0.05, 1.0) = 0.18;
uniform float refraction_strength : hint_range(0.0, 0.06) = 0.014;
uniform float wave_amp : hint_range(0.0, 0.25) = 0.044;
uniform float wave_speed : hint_range(0.2, 3.0) = 1.15;
uniform float caustic_strength : hint_range(0.0, 0.6) = 0.20;
uniform float rain_intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec4 sky_reflect_top : source_color = vec4(0.22, 0.50, 0.84, 1.0);
uniform vec4 sky_reflect_horizon : source_color = vec4(0.86, 0.85, 0.78, 1.0);
uniform vec2 ripple_center = vec2(-999.0, -999.0);
uniform float ripple_age = 99.0;
uniform vec2 focus_position = vec2(0.0);
uniform float focus_strength : hint_range(0.0, 1.0) = 0.0;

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

	float a1 = wave_amp;
	float a2 = wave_amp * 0.55;
	float a3 = wave_amp * 0.30;

	// Ondas Gerstner reais (deslocamento orbital XZ + Y)
	vec2 xz_disp = d1 * (cos(p1) * a1 * 0.75)
		+ d2 * (cos(p2) * a2 * 0.65)
		+ d3 * (cos(p3) * a3 * 0.55);
	float h = sin(p1) * a1 + sin(p2) * a2 + sin(p3) * a3;

	VERTEX.xz += xz_disp;
	VERTEX.y += h;

	vec2 slope = cos(p1) * d1 * (a1 * 0.72)
		+ cos(p2) * d2 * (a2 * 1.15)
		+ cos(p3) * d3 * (a3 * 1.85);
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
	float focus = (1.0 - smoothstep(1.2, 4.0, distance(v_world_pos.xz, focus_position))) * focus_strength;
	vec2 refr_uv = clamp(SCREEN_UV + ripple_offset * refraction_strength * clamp(water_depth, 0.05, 1.2) * (1.0 - 0.72 * focus), vec2(0.002), vec2(0.998));
	vec3 refr_bg = textureLod(screen_tex, refr_uv, 0.0).rgb;

	vec3 water_tint = mix(shallow_color.rgb, deep_color.rgb, depth_k);
	float opacity = mix(shallow_color.a, deep_color.a, smoothstep(0.04, 0.88, depth_k));

	// Subtle caustics only in shallow water without washing out sand contrast
	float caus_a = sin(v_world_pos.x * 2.4 + r1 * 4.2 + t * 2.0);
	float caus_b = sin(v_world_pos.z * 2.6 + r2 * 4.2 - t * 1.7);
	float caustics = smoothstep(0.60, 0.94, abs(caus_a * caus_b));
	vec3 shallow_lit = refr_bg + vec3(0.24, 0.72, 0.76) * caustics * caustic_strength * (1.0 - depth_k);

	vec3 col = mix(shallow_lit, water_tint, opacity);

	// Tight stylized foam ribbon ONLY right at contact edges (shore, pier pilings, boat, pillar)
	float shore_wave = sin(water_depth * 24.0 - TIME * 2.8 + r1 * 3.0) * 0.5 + 0.5;
	float foam_band = (1.0 - smoothstep(foam_depth * 0.18, foam_depth, water_depth)) * step(0.001, water_depth);
	float foam_ring = step(0.68, shore_wave) * (1.0 - smoothstep(foam_depth * 0.65, foam_depth * 1.45, water_depth)) * 0.42;
	float foam_mask = clamp(max(foam_band * (0.72 + 0.28 * r2), foam_ring), 0.0, 1.0);

	// Reflexo Fresnel dinâmico sincronizado com céu de dia/entardecer/noite
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.2);
	vec3 reflect_col = mix(sky_reflect_horizon.rgb, sky_reflect_top.rgb, clamp(fresnel * 1.35, 0.0, 1.0));
	col = mix(col, reflect_col, fresnel * 0.34 * (1.0 - 0.55 * focus));

	if (ripple_age < 2.2) {
		float dist_r = length(v_world_pos.xz - ripple_center);
		float ring_r = ripple_age * 3.6;
		float ring_band = (1.0 - smoothstep(0.0, 0.45, abs(dist_r - ring_r))) * (1.0 - clamp(ripple_age / 2.2, 0.0, 1.0));
		col = mix(col, foam_color.rgb, ring_band * 0.55);
	}

	if (rain_intensity > 0.01) {
		float rain_p = ripple_noise(v_world_pos.xz * 4.8 + vec2(TIME * 3.1, -TIME * 2.4));
		float rain_ring = smoothstep(0.84, 0.96, abs(sin((rain_p * 12.0) - TIME * 7.5)));
		col = mix(col, foam_color.rgb, rain_ring * rain_intensity * 0.34);
	}
	col = mix(col, foam_color.rgb, foam_mask * foam_color.a);

	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = 1.0;
}

void light() {
	vec3 norm_light = LIGHT_COLOR / 3.14159;
	float ndl = max(dot(NORMAL, LIGHT), 0.0);
	float sky_wrap = 0.82 + 0.18 * smoothstep(0.05, 0.55, ndl * ATTENUATION);
	DIFFUSE_LIGHT += norm_light * sky_wrap * 0.72;

	vec3 h_vec = normalize(LIGHT + VIEW);
	float spec = smoothstep(0.96, 0.988, dot(NORMAL, h_vec)) * ATTENUATION;
	SPECULAR_LIGHT += norm_light * vec3(1.0, 0.96, 0.88) * spec * 0.36;
}

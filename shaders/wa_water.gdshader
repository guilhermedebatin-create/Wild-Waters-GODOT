shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

// Água cristalina no raso e cobalto no fundo sem mancha leitosa (Godot 4.8 Forward+)
uniform sampler2D bed_depth_tex : repeat_disable, filter_linear;

uniform vec4 shallow_color : source_color = vec4(0.325, 0.714, 0.643, 0.16);
uniform vec4 deep_color : source_color = vec4(0.094, 0.494, 0.529, 0.89);
uniform vec4 foam_color : source_color = vec4(0.92, 0.96, 0.95, 0.85);

uniform float depth_distance : hint_range(0.5, 10.0) = 4.2;
uniform float foam_depth : hint_range(0.05, 1.0) = 0.30;
uniform float wave_amp : hint_range(0.0, 0.25) = 0.044;
uniform float wave_speed : hint_range(0.2, 3.0) = 1.15;
uniform float caustic_strength : hint_range(0.0, 0.6) = 0.20;
uniform float rain_intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec4 sky_reflect_top : source_color = vec4(0.22, 0.50, 0.84, 1.0);
uniform vec4 sky_reflect_horizon : source_color = vec4(0.86, 0.85, 0.78, 1.0);
uniform vec2 falls_base = vec2(-999.0);
uniform vec2 ripple_center = vec2(-999.0, -999.0);
uniform float ripple_age = 99.0;
uniform vec2 focus_position = vec2(0.0);
uniform float focus_strength : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world_pos;

// Local hull coordinates include scale, pitch, roll and heave.
uniform mat4 world_to_hull;
uniform vec4 hull_sections[5]; // z, beam radius, bottom radius, keel
uniform float gunwale[5];
uniform bool hull_enabled = false;

bool inside_hull(vec3 p) {
	if (p.z < hull_sections[0].x || p.z > hull_sections[4].x || abs(p.x) > 1.0) {
		return false;
	}
	int i = p.z < hull_sections[2].x ? (p.z < hull_sections[1].x ? 0 : 1)
		: (p.z < hull_sections[3].x ? 2 : 3);
	vec4 a = hull_sections[i];
	vec4 b = hull_sections[i + 1];
	float t = (p.z - a.x) / (b.x - a.x);
	vec3 profile = mix(a.yzw, b.yzw, t);
	float h = p.y - profile.z;
	float rim = mix(gunwale[i], gunwale[i + 1], t) - profile.z;
	float width = h < 0.09 ? profile.y * h / 0.09
		: mix(profile.y, profile.x, (h - 0.09) / (rim - 0.09));
	return h >= 0.0 && h <= rim && abs(p.x) < width;
}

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
	if (hull_enabled && inside_hull((world_to_hull * vec4(v_world_pos, 1.0)).xyz)) {
		discard;
	}
	float t = TIME * 0.45;
	float r1 = ripple_noise(v_world_pos.xz * 1.45 + vec2(t, t * 0.65));
	float r2 = ripple_noise(v_world_pos.xz * 2.75 - vec2(t * 0.85, -t * 0.55));

	vec2 bed_uv = (v_world_pos.xz - vec2(-80.0, -55.0)) / vec2(112.0, 110.0);
	float water_depth = texture(bed_depth_tex, clamp(bed_uv, vec2(0.0), vec2(1.0))).r * 6.0;

	float depth_k = clamp(1.0 - exp(-water_depth / max(depth_distance, 0.1)), 0.0, 1.0);
	float focus = (1.0 - smoothstep(1.2, 4.0, distance(v_world_pos.xz, focus_position))) * focus_strength;
	vec3 water_tint = mix(shallow_color.rgb, deep_color.rgb, smoothstep(0.06, 0.65, depth_k));
	float opacity = mix(shallow_color.a, deep_color.a, smoothstep(0.04, 0.74, depth_k));

	// Subtle caustics only in shallow water without washing out sand contrast
	float caus_a = sin(v_world_pos.x * 2.4 + r1 * 4.2 + t * 2.0);
	float caus_b = sin(v_world_pos.z * 2.6 + r2 * 4.2 - t * 1.7);
	float caustics = smoothstep(0.60, 0.94, abs(caus_a * caus_b));
	float wash = ripple_noise(v_world_pos.xz * vec2(0.16, 0.27) + vec2(t * 0.03, 0.0));
	vec3 col = water_tint * mix(0.88, 1.10, wash);
	col += vec3(0.08, 0.25, 0.21) * caustics * caustic_strength * (1.0 - depth_k) * (1.0 - focus * 0.7);

	// Tight stylized foam ribbon ONLY right at contact edges (shore, pier pilings, boat, pillar)
	float shore_wave = sin(water_depth * 24.0 - TIME * 2.8 + r1 * 3.0) * 0.5 + 0.5;
	float foam_band = (1.0 - smoothstep(foam_depth * 0.12, foam_depth * (0.65 + 0.70 * r1), water_depth)) * step(0.001, water_depth);
	float foam_ring = step(0.68, shore_wave) * (1.0 - smoothstep(foam_depth * 0.65, foam_depth * 1.45, water_depth)) * 0.42;
	float foam_mask = clamp(max(foam_band * (0.72 + 0.28 * r2), foam_ring), 0.0, 1.0);

	// Reflexo Fresnel dinâmico sincronizado com céu de dia/entardecer/noite
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.2);
	vec3 reflect_col = mix(sky_reflect_horizon.rgb, sky_reflect_top.rgb, clamp(fresnel * 1.35, 0.0, 1.0));
	col = mix(col, reflect_col, fresnel * 0.14 * (1.0 - 0.55 * focus));

	vec2 impact = v_world_pos.xz - falls_base;
	float radius = length(impact * vec2(0.59, 1.0));
	if (radius < 4.0) {
		float spread = radius + 0.32 * (r2 - 0.5);
		float front = smoothstep(0.75, 1.0, cos(spread * 8.0 - TIME * 4.0));
		float froth = (1.0 - smoothstep(0.25, 1.42, spread)) * (0.47 + r1 * 0.53);
		foam_mask = max(foam_mask, froth + 0.31 * front * (1.0 - smoothstep(1.0, 3.7, radius)));
		foam_mask = min(1.0, foam_mask);
	}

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
	ALPHA = mix(opacity, 0.95, foam_mask * foam_color.a);
}

void light() {
	vec3 norm_light = LIGHT_COLOR / 3.14159;
	float ndl = max(dot(NORMAL, LIGHT), 0.0);
	float sky_wrap = 0.82 + 0.18 * smoothstep(0.05, 0.55, ndl * ATTENUATION);
	DIFFUSE_LIGHT += norm_light * sky_wrap * 0.72 * ATTENUATION;

	vec3 h_vec = normalize(LIGHT + VIEW);
	float glint = max(dot(NORMAL, h_vec), 0.0);
	float spec = (LIGHT_IS_DIRECTIONAL ? 0.48*pow(glint, 20.0) + 0.60*pow(glint, 100.0) : smoothstep(0.93, 0.985, glint)) * ATTENUATION;
	SPECULAR_LIGHT += norm_light * vec3(1.0, 0.96, 0.88) * spec * 0.10;
}

shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

uniform vec4 flow_top_color : source_color = vec4(0.18, 0.72, 0.80, 0.90);
uniform vec4 flow_bot_color : source_color = vec4(0.76, 0.94, 0.94, 0.96);
uniform vec4 foam_streak_color : source_color = vec4(0.95, 0.98, 0.95, 1.0);
uniform float flow_speed : hint_range(0.5, 6.0) = 2.6;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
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
	float t = TIME * flow_speed;
	float wave = sin(UV.y * 12.0 - t * 3.0 + VERTEX.x * 1.8) * 0.08;
	VERTEX.z += wave;
}

void fragment() {
	float t = TIME * flow_speed;
	vec2 flow_uv1 = vec2(UV.x * 7.5, UV.y * 3.2 - t * 0.85);
	vec2 flow_uv2 = vec2(UV.x * 14.0 + 0.35, UV.y * 5.0 - t * 1.35);

	float n1 = vnoise(flow_uv1);
	float n2 = vnoise(flow_uv2);
	float streaks = smoothstep(0.46, 0.84, n1 * 0.58 + n2 * 0.52);

	// Extra frothy lip at the top crest and splash band at the base
	float crest_foam = 1.0 - smoothstep(0.0, 0.14, UV.y);
	float base_foam = smoothstep(0.76, 1.0, UV.y);
	float foam = clamp(streaks * 0.85 + crest_foam * 0.8 + base_foam * 0.9, 0.0, 1.0);

	vec3 base = mix(flow_top_color.rgb, flow_bot_color.rgb, UV.y);
	vec3 col = mix(base, foam_streak_color.rgb, foam * 0.82);

	ALBEDO = col;
	ROUGHNESS = 0.85;
	EMISSION = foam_streak_color.rgb * (base_foam * 0.25 + streaks * 0.10);
	ALPHA = clamp(mix(0.86, 0.98, foam), 0.0, 1.0);
}

void light() {
	vec3 norm_light = LIGHT_COLOR / 3.14159;
	float ndl = max(dot(NORMAL, LIGHT), 0.0);
	DIFFUSE_LIGHT += norm_light * (0.58 + 0.42 * ndl * ATTENUATION);
}

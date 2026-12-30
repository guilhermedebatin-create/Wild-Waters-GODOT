shader_type spatial;
render_mode cull_back, depth_draw_opaque;

// Direção artística: Entre Wild Arms 2 (aquarela calorosa) e Wild Arms 3 (cel-shading nítido + sombra colorida)
uniform vec4 base_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_texture = false;

uniform vec4 shadow_tint : source_color = vec4(0.36, 0.30, 0.56, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.86, 0.58, 1.0);
uniform float rim_power : hint_range(1.0, 8.0) = 3.8;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.16;

uniform float shade_threshold : hint_range(-0.5, 0.5) = 0.08;
uniform float highlight_threshold : hint_range(0.1, 0.95) = 0.62;
uniform float shade_softness : hint_range(0.005, 0.25) = 0.05;
uniform float watercolor_strength : hint_range(0.0, 0.35) = 0.12;

uniform bool use_sandstone_strata = false;
uniform vec4 strata_light : source_color = vec4(0.76, 0.43, 0.26, 1.0);
uniform vec4 strata_mid : source_color = vec4(0.62, 0.31, 0.21, 1.0);
uniform vec4 strata_dark : source_color = vec4(0.42, 0.20, 0.16, 1.0);

uniform float wind_amp : hint_range(0.0, 0.25) = 0.0;
uniform float wind_speed : hint_range(0.2, 5.0) = 1.8;

varying vec3 v_world_pos;
varying vec3 v_vert_col;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void vertex() {
	v_vert_col = COLOR.rgb;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (wind_amp > 0.0001) {
		float h_factor = clamp(VERTEX.y * 0.75, 0.0, 1.5);
		float phase = TIME * wind_speed + wp.x * 0.65 + wp.z * 0.45;
		VERTEX.x += sin(phase) * wind_amp * h_factor;
		VERTEX.z += cos(phase * 0.8) * wind_amp * 0.6 * h_factor;
	}
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 col = base_color.rgb * v_vert_col;
	if (use_texture) {
		col *= texture(albedo_tex, UV).rgb;
	}

	if (use_sandstone_strata) {
		float n_big = value_noise(v_world_pos.xz * 0.14 + vec2(v_world_pos.y * 0.12));
		float n_fine = value_noise(vec2(v_world_pos.x * 0.35 + v_world_pos.z * 0.35, v_world_pos.y * 1.45));
		float strata = fract(v_world_pos.y * 0.32 + n_big * 0.75);
		vec3 rock_col = mix(strata_dark.rgb, strata_mid.rgb, smoothstep(0.15, 0.45, strata));
		rock_col = mix(rock_col, strata_light.rgb, smoothstep(0.58, 0.85, n_fine));
		float top_dust = smoothstep(0.58, 0.90, NORMAL.y);
		col = mix(col * rock_col * 1.18, vec3(0.76, 0.56, 0.38), top_dust * 0.58);
	}

	// Textura orgânica de aquarela / pinceladas suaves em espaço do mundo
	float brush = value_noise(v_world_pos.xz * 1.3 + v_world_pos.y * 0.7) * 0.65
		+ value_noise(v_world_pos.xz * 4.5) * 0.35;
	col *= 1.0 + (brush - 0.5) * watercolor_strength;

	ALBEDO = clamp(col, vec3(0.02), vec3(0.92));
	ROUGHNESS = 0.92;
	METALLIC = 0.0;
}

void light() {
	// Em Godot Forward+, LIGHT_COLOR inclui fator físico (~PI); normalizamos para não estourar bloom!
	float ndl = dot(NORMAL, LIGHT);
	float lit_val = ndl * ATTENUATION;

	float step1 = smoothstep(shade_threshold - shade_softness, shade_threshold + shade_softness, lit_val);
	float step2 = smoothstep(highlight_threshold - shade_softness, highlight_threshold + shade_softness, lit_val);

	vec3 shadow_col = shadow_tint.rgb * 0.52;
	vec3 mid_col = vec3(0.86, 0.84, 0.80);
	vec3 high_col = vec3(0.98, 0.94, 0.88);

	vec3 ramp = mix(shadow_col, mid_col, step1);
	ramp = mix(ramp, high_col, step2 * 0.42);

	vec3 norm_light = LIGHT_COLOR / 3.14159;
	DIFFUSE_LIGHT += norm_light * ramp * 0.88;

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	float rim_mask = step1 * smoothstep(0.55, 0.92, fresnel);
	SPECULAR_LIGHT += norm_light * rim_color.rgb * rim_mask * rim_strength;
}

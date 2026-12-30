shader_type spatial;
render_mode cull_back, depth_draw_opaque;

// Direção artística: Entre Wild Arms 2 (aquarela/textura orgânica) e Wild Arms 3 (cel-shading + sombra colorida)
uniform vec4 base_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_texture = false;

uniform vec4 shadow_tint : source_color = vec4(0.38, 0.32, 0.56, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.88, 0.62, 1.0);
uniform float rim_power : hint_range(1.0, 8.0) = 3.2;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.28;

uniform float shade_threshold : hint_range(-0.5, 0.5) = 0.08;
uniform float highlight_threshold : hint_range(0.1, 0.95) = 0.58;
uniform float shade_softness : hint_range(0.005, 0.25) = 0.045;
uniform float watercolor_strength : hint_range(0.0, 0.35) = 0.10;

uniform bool use_sandstone_strata = false;
uniform vec4 strata_light : source_color = vec4(0.80, 0.47, 0.30, 1.0);
uniform vec4 strata_dark : source_color = vec4(0.50, 0.24, 0.19, 1.0);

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
		float strata_wobble = value_noise(v_world_pos.xz * 0.25) * 1.4;
		float band = sin((v_world_pos.y + strata_wobble) * 2.2) * 0.5 + 0.5;
		float top_dust = smoothstep(0.55, 0.92, NORMAL.y);
		vec3 rock_col = mix(strata_dark.rgb, strata_light.rgb, smoothstep(0.22, 0.78, band));
		col = mix(col * rock_col * 1.35, vec3(0.84, 0.66, 0.45), top_dust * 0.42);
	}

	// Leve textura de pigmento/papel aquarelado para quebrar superfícies chapadas
	float brush = value_noise(v_world_pos.xz * 1.6 + v_world_pos.y * 0.9) * 0.65
		+ value_noise(v_world_pos.xz * 5.2) * 0.35;
	col *= 1.0 + (brush - 0.5) * watercolor_strength;

	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	ROUGHNESS = 0.88;
	METALLIC = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit_val = ndl * ATTENUATION;

	float step1 = smoothstep(shade_threshold - shade_softness, shade_threshold + shade_softness, lit_val);
	float step2 = smoothstep(highlight_threshold - shade_softness, highlight_threshold + shade_softness, lit_val);

	vec3 shadow_col = shadow_tint.rgb * 0.68;
	vec3 mid_col = vec3(0.95, 0.92, 0.88);
	vec3 high_col = vec3(1.14, 1.08, 0.98);

	vec3 ramp = mix(shadow_col, mid_col, step1);
	ramp = mix(ramp, high_col, step2 * 0.65);

	DIFFUSE_LIGHT += LIGHT_COLOR * ramp * 0.82;

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	float rim_mask = step1 * smoothstep(0.45, 0.85, fresnel);
	SPECULAR_LIGHT += LIGHT_COLOR * rim_color.rgb * rim_mask * rim_strength;
}

shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform sampler2D fish_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D wash_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform bool use_wc_wash = false;

uniform vec4 shadow_tint : source_color = vec4(0.28, 0.30, 0.56, 1.0);
uniform vec4 rim_color : source_color = vec4(0.95, 0.96, 1.0, 1.0);
uniform vec4 tint_mult : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float shade_threshold : hint_range(-0.5, 0.6) = 0.06;
uniform float highlight_threshold : hint_range(0.1, 0.95) = 0.58;
uniform float shade_softness : hint_range(0.01, 0.35) = 0.12;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.28;
uniform float rim_power : hint_range(1.0, 8.0) = 2.8;

uniform float swim_time = 0.0;
uniform float flex_amp : hint_range(0.0, 0.35) = 0.075;
uniform float flex_freq : hint_range(0.5, 24.0) = 6.5;
uniform float flex_phase : hint_range(0.0, 6.28318) = 0.0;
uniform float emissive_boost : hint_range(0.0, 4.0) = 1.65;

varying vec3 v_world_pos;
varying vec4 v_vert_col;
varying float v_emissive;

void vertex() {
	float flex = UV2.x;
	v_emissive = UV2.y;
	v_vert_col = COLOR;

	// S-wave sinusoidal swimming undulation along fish body (+Z = nose, -Z = tail)
	float wave = sin(swim_time * flex_freq + flex_phase - VERTEX.z * 5.2) * flex * flex_amp;
	VERTEX.x += wave;
	VERTEX.y += cos(swim_time * flex_freq * 0.5 + flex_phase) * flex * flex_amp * 0.10;

	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 atlas_col = texture(fish_atlas, UV).rgb;
	vec3 col = atlas_col * v_vert_col.rgb * tint_mult.rgb;

	if (use_wc_wash) {
		float w = texture(wash_tex, v_world_pos.xz * 0.12).r - 0.5;
		col *= 1.0 + w * 0.14;
	}

	ALBEDO = col;
	ROUGHNESS = 0.82;
	METALLIC = 0.04;
	SPECULAR = 0.12;
	EMISSION = col * (v_emissive * emissive_boost);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float band1 = smoothstep(shade_threshold - shade_softness, shade_threshold + shade_softness, ndl);
	float band2 = smoothstep(highlight_threshold - shade_softness, highlight_threshold + shade_softness, ndl);

	vec3 albedo_lit = ALBEDO * (1.0 + band2 * 0.14);
	vec3 cool_shadow = mix(ALBEDO * shadow_tint.rgb, shadow_tint.rgb * dot(ALBEDO, vec3(0.32, 0.48, 0.20)), 0.35);

	float light_fac = band1 * ATTENUATION;
	vec3 shaded = mix(cool_shadow, albedo_lit, light_fac);

	vec3 norm_light = LIGHT_COLOR / 3.14159;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	float rim = fres * rim_strength * smoothstep(-0.15, 0.55, ndl) * ATTENUATION;

	DIFFUSE_LIGHT += shaded * norm_light + rim_color.rgb * rim * norm_light;
}

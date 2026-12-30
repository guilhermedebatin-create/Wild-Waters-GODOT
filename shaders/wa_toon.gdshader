shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec4 base_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_texture = false;

uniform sampler2D secondary_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_terrain_blend = false;

uniform bool use_triplanar = true;
uniform float triplanar_scale = 0.35;
uniform vec2 uv_scale = vec2(1.0, 1.0);

uniform vec4 shadow_tint : source_color = vec4(0.32, 0.25, 0.42, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.88, 0.72, 1.0);
uniform float shade_threshold : hint_range(-0.5, 0.6) = 0.08;
uniform float highlight_threshold : hint_range(0.1, 0.95) = 0.58;
uniform float shade_softness : hint_range(0.01, 0.35) = 0.09;
uniform float shadow_saturation : hint_range(0.0, 1.0) = 0.55;
uniform float hatch_strength : hint_range(0.0, 1.0) = 0.26;
uniform float hatch_scale : hint_range(0.5, 4.0) = 1.65;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.24;
uniform float rim_power : hint_range(1.0, 8.0) = 3.2;

uniform vec4 emissive_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emissive_strength : hint_range(0.0, 8.0) = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_nrm;

vec3 sample_triplanar(sampler2D tex, vec3 wp, vec3 wn, float sc) {
	vec3 bw = pow(max(abs(wn), vec3(0.001)), vec3(5.0));
	bw /= (bw.x + bw.y + bw.z);
	vec3 sx = texture(tex, wp.zy * sc).rgb;
	vec3 sy = texture(tex, wp.xz * sc).rgb;
	vec3 sz = texture(tex, wp.xy * sc).rgb;
	return sx * bw.x + sy * bw.y + sz * bw.z;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 col = base_color.rgb;
	if (use_texture) {
		vec3 tex_col;
		if (use_triplanar) {
			tex_col = sample_triplanar(albedo_tex, v_world_pos, v_world_nrm, triplanar_scale);
			if (use_terrain_blend) {
				vec3 bed_col = sample_triplanar(secondary_tex, v_world_pos, v_world_nrm, triplanar_scale * 1.15);
				float lum_break = (tex_col.r - bed_col.g) * 0.22;
				float shore_t = smoothstep(0.02, 0.55, v_world_pos.y + lum_break);
				tex_col = mix(bed_col, tex_col, shore_t);
				// Subtle dark wet mud/stone band right along the waterline
				float wet_band = 1.0 - smoothstep(0.0, 0.28, abs(v_world_pos.y - 0.11));
				tex_col *= mix(1.0, 0.78, wet_band * 0.75);
			}
		} else {
			tex_col = texture(albedo_tex, UV * uv_scale).rgb;
		}
		col = tex_col * base_color.rgb;
	}
	ALBEDO = col;
	ROUGHNESS = 0.92;
	METALLIC = 0.0;
	SPECULAR = 0.06;
	EMISSION = emissive_color.rgb * emissive_strength;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float band1 = smoothstep(shade_threshold - shade_softness, shade_threshold + shade_softness, ndl);
	float band2 = smoothstep(highlight_threshold - shade_softness, highlight_threshold + shade_softness, ndl);

	vec3 albedo_lit = ALBEDO * (1.0 + band2 * 0.12);
	vec3 cool_shadow = mix(ALBEDO * shadow_tint.rgb, shadow_tint.rgb * dot(ALBEDO, vec3(0.35, 0.50, 0.15)), shadow_saturation * 0.45);

	// Wild Arms 3 signature angled ink hatching in shaded zones
	float in_shadow = (1.0 - band1) * ATTENUATION;
	if (hatch_strength > 0.01 && in_shadow > 0.02) {
		float h1 = sin((FRAGCOORD.x + FRAGCOORD.y) * (0.58 * hatch_scale));
		float line1 = smoothstep(0.72, 0.96, h1);
		float deep_shadow = smoothstep(0.15, -0.35, ndl);
		float h2 = sin((FRAGCOORD.x - FRAGCOORD.y) * (0.58 * hatch_scale));
		float line2 = smoothstep(0.76, 0.97, h2) * deep_shadow;
		float hatch = clamp(line1 + line2 * 0.8, 0.0, 1.0) * hatch_strength * in_shadow;
		cool_shadow = mix(cool_shadow, shadow_tint.rgb * 0.48, hatch);
	}

	float light_fac = band1 * ATTENUATION;
	vec3 shaded = mix(cool_shadow, albedo_lit, light_fac);

	// Normalize Godot 4 Forward+ PI-scaled LIGHT_COLOR
	vec3 norm_light = LIGHT_COLOR / 3.14159;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	float rim = fres * rim_strength * smoothstep(-0.15, 0.45, ndl) * ATTENUATION;

	DIFFUSE_LIGHT += shaded * norm_light + rim_color.rgb * rim * norm_light;
}

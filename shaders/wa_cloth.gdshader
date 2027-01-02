shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec4 base_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_texture = false;

uniform sampler2D secondary_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_terrain_blend = false;
uniform bool submerged_rock = false;
uniform float sandstone_wash = 0.0;
uniform float strata_strength : hint_range(0.0, 1.0) = 0.0;

uniform sampler2D wash_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D paper_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform bool use_wc_maps = false;

uniform bool use_triplanar = true;
uniform float triplanar_scale = 0.35;
uniform vec2 uv_scale = vec2(1.0, 1.0);

uniform float watercolor_wash_strength : hint_range(0.0, 0.6) = 0.24;
uniform float watercolor_paper_strength : hint_range(0.0, 0.25) = 0.045;
uniform float pigment_edge_strength : hint_range(0.0, 0.6) = 0.20;
uniform float wash_world_scale : hint_range(0.02, 0.5) = 0.085;
uniform float paper_world_scale : hint_range(0.1, 2.0) = 0.42;

uniform vec4 shadow_tint : source_color = vec4(0.32, 0.30, 0.56, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.94, 0.84, 1.0);
uniform float shade_threshold : hint_range(-0.5, 0.6) = 0.08;
uniform float highlight_threshold : hint_range(0.1, 0.95) = 0.62;
uniform float highlight_strength : hint_range(0.0, 0.3) = 0.10;
uniform float shade_softness : hint_range(0.01, 0.35) = 0.11;
uniform float shadow_saturation : hint_range(0.0, 1.0) = 0.60;
uniform float hatch_strength : hint_range(0.0, 1.0) = 0.08;
uniform float hatch_scale : hint_range(0.5, 4.0) = 1.65;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.22;
uniform float rim_power : hint_range(1.0, 8.0) = 3.2;

uniform vec4 emissive_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emissive_strength : hint_range(0.0, 8.0) = 0.0;
uniform float peeling_strength : hint_range(0.0, 0.5) = 0.0;
uniform bool interior_window = false;
uniform float ps1_dither : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_nrm;
varying vec4 v_paint;
varying float v_road;

vec3 sample_triplanar(sampler2D tex, vec3 wp, vec3 wn, float sc) {
	vec3 bw = pow(max(abs(wn), vec3(0.001)), vec3(5.0));
	bw /= (bw.x + bw.y + bw.z);
	vec3 sx = texture(tex, wp.zy * sc).rgb;
	vec3 sy = texture(tex, wp.xz * sc).rgb;
	vec3 sz = texture(tex, wp.xy * sc).rgb;
	return sx * bw.x + sy * bw.y + sz * bw.z;
}

float sample_triplanar_r(sampler2D tex, vec3 wp, vec3 wn, float sc) {
	vec3 bw = pow(max(abs(wn), vec3(0.001)), vec3(4.0));
	bw /= (bw.x + bw.y + bw.z);
	float sx = texture(tex, wp.zy * sc).r;
	float sy = texture(tex, wp.xz * sc).r;
	float sz = texture(tex, wp.xy * sc).r;
	return sx * bw.x + sy * bw.y + sz * bw.z;
}

void vertex() {
	float edge = smoothstep(-0.575, 0.575, VERTEX.z);
	VERTEX.y += edge * (sin(TIME * 2.0 + VERTEX.x * 2.6 - VERTEX.z * 3.5) * 0.035 + sin(TIME * 3.2 - VERTEX.x * 4.0) * 0.012);
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_paint = COLOR;
	v_road = UV2.x;
}

void fragment() {
	vec3 col = base_color.rgb;
	if (use_texture) {
		vec3 tex_col;
		if (use_triplanar) {
			tex_col = sample_triplanar(albedo_tex, v_world_pos, v_world_nrm, triplanar_scale);
			if (use_terrain_blend) {
				vec3 bed_col = sample_triplanar(secondary_tex, v_world_pos, v_world_nrm, triplanar_scale * 1.15);
				float lum_break = (tex_col.r - bed_col.g) * 0.18;
				float shore_t = smoothstep(0.02, 0.52, v_world_pos.y + lum_break);
				tex_col = mix(bed_col, tex_col, shore_t);
				float wet_band = 1.0 - smoothstep(0.0, 0.24, abs(v_world_pos.y - 0.10));
				tex_col *= mix(1.0, 0.82, wet_band * 0.65);
			}
		} else {
			tex_col = texture(albedo_tex, UV * uv_scale).rgb;
		}
		col = tex_col * base_color.rgb;
	}
	if (use_terrain_blend) {
		// A pintura do terreno distingue areia molhada, leito e trilhas.
		vec3 tint = clamp(v_paint.rgb / vec3(0.66, 0.45, 0.29), vec3(0.60), vec3(1.45));
		col *= mix(vec3(1.0), tint, 0.55);
		float grain = sample_triplanar_r(wash_tex, v_world_pos, v_world_nrm, 0.62);
		float road = 1.0 - smoothstep(0.70, 1.12, v_road + (grain - 0.5) * 0.19);
		vec3 packed_earth = mix(col * vec3(0.63, 0.68, 0.67), vec3(0.36, 0.24, 0.14), 0.18) * (0.94 + grain * 0.12);
		float rut = 1.0 - smoothstep(0.035, 0.13, abs(v_road - 0.48));
		packed_earth *= 1.0 - rut * 0.10;
		col = mix(col, packed_earth, road);
	}
	if (strata_strength > 0.0) {
		float y = v_world_pos.y + sin(v_world_pos.x * 0.33 + v_world_pos.z * 0.27) * 0.28
			+ sin(v_world_pos.z * 0.71 - v_world_pos.x * 0.19) * 0.12;
		float pigment = sample_triplanar_r(wash_tex, v_world_pos, v_world_nrm, 0.13);
		y += 0.58 * (pigment - 0.5);
		float light_layer = smoothstep(0.48, 0.98, sin(y * 3.7 + sin(y * 1.31)));
		col *= mix(vec3(0.83, 0.73, 0.72), vec3(1.17, 1.12, 1.03),
			smoothstep(-0.95, 0.95, sin(y * 1.67 + pigment * 2.0))) * strata_strength + (1.0 - strata_strength);
		float dark_layer = smoothstep(0.81, 0.99, sin(y * 2.2 + 0.8));
		col = mix(col, col * vec3(1.28, 1.13, 0.91), light_layer * strata_strength);
		col *= 1.0 - dark_layer * 0.16 * strata_strength;
		float ochre = smoothstep(0.25,0.85,pigment) * sandstone_wash;
		col.gb += col.r * vec2(.078,.023) * ochre;
	}

	// World-space Wild Arms 3 Watercolor Washes, Subtle Cold-Press Paper & Edge Pigment Pooling
	if (use_wc_maps) {
		float wash_m = sample_triplanar_r(wash_tex, v_world_pos, v_world_nrm, wash_world_scale);
		float wash_l = sample_triplanar_r(wash_tex, v_world_pos + vec3(4.2, 1.7, 7.3), v_world_nrm, wash_world_scale * 0.45);
		float paper = sample_triplanar_r(paper_tex, v_world_pos, v_world_nrm, paper_world_scale);

		// Organic medium/large washes with subtle warm/cool hue shift inside same surface
		float blotch = (wash_m * 0.62 + wash_l * 0.38) - 0.5;
		vec3 cool_pigment = col * vec3(0.92, 0.94, 1.06);
		vec3 warm_pigment = col * vec3(1.05, 1.01, 0.94);
		col = mix(cool_pigment, warm_pigment, smoothstep(-0.22, 0.22, blotch));
		col *= 1.0 + blotch * watercolor_wash_strength;

		// Pigment pooling near watercolor wash boundaries & grazing geometry edges
		float wash_ring = 1.0 - smoothstep(0.0, 0.10, abs(wash_m - 0.52));
		float rim_view = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 1.75);
		float edge_pool = clamp(wash_ring * 0.45 + rim_view * 0.65, 0.0, 1.0) * pigment_edge_strength;
		col = mix(col, col * vec3(0.84, 0.80, 0.92), edge_pool);

		// Very subtle cold-pressed paper tooth anchored in 3D space
		col *= 1.0 + (paper - 0.5) * watercolor_paper_strength;

		// Pintura descascada discreta ancorada no espaço 3D (quando peeling_strength > 0)
		if (peeling_strength > 0.005) {
			float peel_m = sample_triplanar_r(wash_tex, v_world_pos * 1.4, v_world_nrm, 0.28);
			float flake = smoothstep(0.66, 0.78, peel_m + (paper - 0.5) * 0.35);
			col = mix(col, col * vec3(0.64, 0.56, 0.48), flake * peeling_strength);
		}
	}

	if (interior_window) {
		float parallax_g = clamp(abs(dot(v_world_nrm, VIEW)), 0.0, 1.0);
		vec3 room_warm = mix(vec3(0.28, 0.16, 0.12), vec3(1.0, 0.80, 0.42), pow(parallax_g, 1.4));
		col = mix(col, room_warm, 0.52);
	}

	if (ps1_dither > 0.05) {
		float q = mix(255.0, 26.0, clamp(ps1_dither, 0.0, 1.0));
		float bayer = fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
		col = clamp(floor(col * q + bayer * 0.35) / q, vec3(0.0), vec3(1.0));
	}

	if ((use_terrain_blend || submerged_rock) && v_world_pos.y < 0.08) {
		vec2 p = v_world_pos.xz * 3.7;
		float t = TIME * 0.73;
		p += 0.55 * sin(p.yx * 1.31 + vec2(t, -t));
		float rays = sin(p.x + t) + sin(p.y - t) + sin(0.81 * (p.x + p.y) + t * 0.66);
		float caustic = 1.0 - smoothstep(0.02, 0.31, abs(rays));
		float fade = smoothstep(-4.2, -0.6, v_world_pos.y) * (1.0 - smoothstep(-0.18, 0.08, v_world_pos.y));
		col += vec3(0.12, 0.20, 0.17) * caustic * fade * max(v_world_nrm.y, 0.0);
	}
	ALBEDO = col;
	ROUGHNESS = 0.94;
	METALLIC = 0.0;
	SPECULAR = 0.04;
	EMISSION = emissive_color.rgb * emissive_strength;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float band1 = smoothstep(shade_threshold - shade_softness, shade_threshold + shade_softness, ndl);
	float band2 = smoothstep(highlight_threshold - shade_softness, highlight_threshold + shade_softness, ndl);

	vec3 albedo_lit = ALBEDO * (1.0 + band2 * highlight_strength);
	vec3 cool_shadow = mix(ALBEDO * shadow_tint.rgb, shadow_tint.rgb * dot(ALBEDO, vec3(0.32, 0.48, 0.20)), shadow_saturation * 0.50);

	// Soft pigment pooling right along the shadow terminator edge
	float terminator_pool = (1.0 - smoothstep(0.0, 0.12, abs(ndl - shade_threshold))) * ATTENUATION * pigment_edge_strength * 0.55;
	cool_shadow = mix(cool_shadow, cool_shadow * shadow_tint.rgb * 1.35, terminator_pool);

	// Discreet optional ink hatch only in deep shadow
	float in_shadow = (1.0 - band1) * ATTENUATION;
	if (hatch_strength > 0.01 && in_shadow > 0.04) {
		float h1 = sin((FRAGCOORD.x + FRAGCOORD.y) * (0.58 * hatch_scale));
		float line1 = smoothstep(0.78, 0.97, h1);
		float hatch = line1 * hatch_strength * in_shadow;
		cool_shadow = mix(cool_shadow, shadow_tint.rgb * 0.58, hatch);
	}

	// Warm reflected sand on the canyon faces, modulated by the sun.
	if (LIGHT_IS_DIRECTIONAL && sandstone_wash > 0.0) {
		float bounce = 0.34 + 0.29 * smoothstep(-0.9, 0.65, ndl);
		cool_shadow = mix(cool_shadow, albedo_lit * vec3(1.0, 0.93, 0.84), bounce * sandstone_wash);
	}
	float light_fac = band1 * ATTENUATION;
	vec3 shaded = mix(cool_shadow, albedo_lit, light_fac);

	vec3 norm_light = LIGHT_COLOR / 3.14159;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	float rim = fres * rim_strength * smoothstep(-0.10, 0.50, ndl) * ATTENUATION;

	DIFFUSE_LIGHT += shaded * norm_light + rim_color.rgb * rim * norm_light;
}

shader_type spatial;
render_mode cull_back, depth_draw_opaque;

// Pintura em Aquarela + Cel-Shading estilo entre Wild Arms 2 e Wild Arms 3 (PC Forward+)
uniform vec4 base_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_texture = false;

uniform sampler2D paper_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D wash_tex : filter_linear_mipmap, repeat_enable;
uniform bool use_wc_maps = false;

// paint_mode: 0 = padrão/orgânico, 1 = tábuas de madeira, 2 = telhas pintadas, 3 = alvenaria/pedra
uniform int paint_mode = 0;

uniform vec4 shadow_tint : source_color = vec4(0.36, 0.30, 0.56, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.86, 0.58, 1.0);
uniform float rim_power : hint_range(1.0, 8.0) = 3.8;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.16;

uniform float shade_threshold : hint_range(-0.5, 0.5) = 0.08;
uniform float highlight_threshold : hint_range(0.1, 0.95) = 0.62;
uniform float shade_softness : hint_range(0.005, 0.25) = 0.055;
uniform float watercolor_strength : hint_range(0.0, 0.5) = 0.22;

uniform bool use_sandstone_strata = false;
uniform vec4 strata_light : source_color = vec4(0.76, 0.43, 0.26, 1.0);
uniform vec4 strata_mid : source_color = vec4(0.62, 0.31, 0.21, 1.0);
uniform vec4 strata_dark : source_color = vec4(0.42, 0.20, 0.16, 1.0);

uniform float wind_amp : hint_range(0.0, 0.25) = 0.0;
uniform float wind_speed : hint_range(0.2, 5.0) = 1.8;

varying vec3 v_world_pos;
varying vec3 v_world_norm;
varying vec3 v_vert_col;
varying float v_paper;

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

vec2 triplanar_wc_uv(vec3 wp, vec3 wn, float scale) {
	vec3 an = abs(wn);
	if (an.y >= an.x && an.y >= an.z) {
		return wp.xz * scale;
	} else if (an.x >= an.z) {
		return wp.zy * scale;
	}
	return wp.xy * scale;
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
	v_world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 col = base_color.rgb * v_vert_col;
	if (use_texture) {
		col *= texture(albedo_tex, UV).rgb;
	}

	vec2 uv_paint = triplanar_wc_uv(v_world_pos, v_world_norm, 0.22);
	vec2 uv_paper = triplanar_wc_uv(v_world_pos, v_world_norm, 0.55);

	float wash_val = value_noise(uv_paint * 3.5);
	float paper_val = value_noise(uv_paper * 9.0);
	if (use_wc_maps) {
		wash_val = texture(wash_tex, uv_paint).r * 0.72 + texture(wash_tex, uv_paint * 2.3 + vec2(0.37, 0.19)).r * 0.28;
		paper_val = texture(paper_tex, uv_paper * 1.4).r;
	}
	v_paper = paper_val;

	if (use_sandstone_strata) {
		float n_big = wash_val;
		float n_fine = value_noise(vec2(v_world_pos.x * 0.35 + v_world_pos.z * 0.35, v_world_pos.y * 1.45));
		float strata = fract(v_world_pos.y * 0.32 + n_big * 0.85);
		vec3 rock_col = mix(strata_dark.rgb, strata_mid.rgb, smoothstep(0.15, 0.45, strata));
		rock_col = mix(rock_col, strata_light.rgb, smoothstep(0.58, 0.85, n_fine));
		float top_dust = smoothstep(0.58, 0.90, v_world_norm.y);
		col = mix(col * rock_col * 1.18, vec3(0.76, 0.56, 0.38), top_dust * 0.58);
	}

	// Padrões pintados à mão conforme o material da arquitetura/cenário
	vec2 mat_uv = triplanar_wc_uv(v_world_pos, v_world_norm, 1.0);
	if (paint_mode == 1) {
		// Tábuas de madeira com veios e variação por tábua
		float plank_idx = floor(mat_uv.y * 3.8 + wash_val * 0.12);
		float seam = smoothstep(0.05, 0.13, fract(mat_uv.y * 3.8));
		float grain = sin(mat_uv.x * 7.5 + sin(mat_uv.y * 14.0 + plank_idx) * 1.8) * 0.5 + 0.5;
		float plank_var = (hash21(vec2(plank_idx, 1.7)) - 0.5) * 0.16;
		col *= (0.88 + grain * 0.14 + plank_var) * mix(0.68, 1.0, seam);
	} else if (paint_mode == 2) {
		// Telhas pintadas em fileiras sobrepostas (aquarela terracota/madeira)
		float row_f = mat_uv.y * 3.4;
		float row_i = floor(row_f);
		float col_u = mat_uv.x * 3.4 + mod(row_i, 2.0) * 0.5;
		float seam_y = smoothstep(0.04, 0.14, fract(row_f));
		float seam_x = smoothstep(0.03, 0.10, fract(col_u));
		float tile_tint = (hash21(vec2(floor(col_u), row_i)) - 0.5) * 0.20;
		col *= (0.94 + tile_tint) * mix(0.72, 1.0, seam_y * seam_x);
	} else if (paint_mode == 3) {
		// Pedra / Alvenaria de arenito com juntas suaves
		float row_f = mat_uv.y * 2.2;
		float row_i = floor(row_f);
		float col_u = mat_uv.x * 1.6 + mod(row_i, 2.0) * 0.5;
		float mortar = smoothstep(0.04, 0.11, fract(row_f)) * smoothstep(0.04, 0.10, fract(col_u));
		float stone_tint = (hash21(vec2(floor(col_u), row_i)) - 0.5) * 0.15;
		col *= (0.95 + stone_tint) * mix(0.74, 1.0, mortar);
	}

	// Efeito de aquarela real: mancha orgânica + acúmulo de pigmento na borda da poça d'água + fibra do papel
	float pigment_edge = 1.0 - smoothstep(0.0, 0.18, abs(wash_val - 0.52));
	float wash_shift = (wash_val - 0.5) * watercolor_strength;
	float paper_grain = (paper_val - 0.5) * (watercolor_strength * 0.45);
	col *= 1.0 + wash_shift + paper_grain - pigment_edge * (watercolor_strength * 0.34);

	// Leve aquecimento nas áreas claras e pigmento frio nas áreas mais lavadas
	col = mix(col, col * vec3(1.04, 0.99, 0.92), clamp(wash_val, 0.0, 1.0) * 0.25);

	ALBEDO = clamp(col, vec3(0.02), vec3(0.90));
	ROUGHNESS = 0.94;
	METALLIC = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	// Fibra do papel quebra suavemente a borda do cel-shading como pincelada no papel
	float paper_edge = (v_paper - 0.5) * 0.08;
	float lit_val = ndl * ATTENUATION + paper_edge;

	float step1 = smoothstep(shade_threshold - shade_softness, shade_threshold + shade_softness, lit_val);
	float step2 = smoothstep(highlight_threshold - shade_softness, highlight_threshold + shade_softness, lit_val);

	vec3 shadow_col = shadow_tint.rgb * 0.54;
	vec3 mid_col = vec3(0.86, 0.84, 0.80);
	vec3 high_col = vec3(0.98, 0.94, 0.88);

	vec3 ramp = mix(shadow_col, mid_col, step1);
	ramp = mix(ramp, high_col, step2 * 0.40);

	vec3 norm_light = LIGHT_COLOR / 3.14159;
	DIFFUSE_LIGHT += norm_light * ramp * 0.88;

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	float rim_mask = step1 * smoothstep(0.56, 0.92, fresnel);
	SPECULAR_LIGHT += norm_light * rim_color.rgb * rim_mask * rim_strength;
}

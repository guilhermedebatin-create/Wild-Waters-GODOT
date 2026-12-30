shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, cull_disabled;

// Contorno em tinta sépia estilizada (estilo Wild Arms 3)
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D normal_tex : hint_normal_roughness_texture, repeat_disable, filter_nearest;

uniform vec4 outline_color : source_color = vec4(0.18, 0.11, 0.16, 0.74);
uniform float outline_thickness : hint_range(0.5, 3.0) = 1.05;
uniform float depth_threshold : hint_range(0.02, 1.5) = 0.28;
uniform float normal_threshold : hint_range(0.1, 1.5) = 0.58;
uniform float max_distance : hint_range(10.0, 180.0) = 68.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float read_linear_depth(vec2 uv, mat4 inv_proj) {
	float d = textureLod(depth_tex, uv, 0.0).r;
	if (d <= 0.00001) {
		return max_distance * 2.0;
	}
	vec3 ndc = vec3(uv * 2.0 - 1.0, d);
	vec4 view_pos = inv_proj * vec4(ndc, 1.0);
	view_pos.xyz /= view_pos.w;
	return -view_pos.z;
}

vec3 read_view_normal(vec2 uv) {
	return normalize(textureLod(normal_tex, uv, 0.0).rgb * 2.0 - 1.0);
}

void fragment() {
	vec2 px = (1.0 / VIEWPORT_SIZE) * outline_thickness;

	float d_c = read_linear_depth(SCREEN_UV, INV_PROJECTION_MATRIX);
	if (d_c >= max_distance) {
		ALPHA = 0.0;
		ALBEDO = outline_color.rgb;
	} else {
		float d_r = read_linear_depth(SCREEN_UV + vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
		float d_l = read_linear_depth(SCREEN_UV - vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
		float d_u = read_linear_depth(SCREEN_UV + vec2(0.0, px.y), INV_PROJECTION_MATRIX);
		float d_d = read_linear_depth(SCREEN_UV - vec2(0.0, px.y), INV_PROJECTION_MATRIX);

		float d_diff = max(max(abs(d_c - d_r), abs(d_c - d_l)), max(abs(d_c - d_u), abs(d_c - d_d)));
		float depth_scale = clamp(d_c * 0.085, 0.65, 4.2);
		float edge_d = smoothstep(depth_threshold * depth_scale, depth_threshold * depth_scale * 2.1, d_diff);

		vec3 n_c = read_view_normal(SCREEN_UV);
		vec3 n_r = read_view_normal(SCREEN_UV + vec2(px.x, 0.0));
		vec3 n_u = read_view_normal(SCREEN_UV + vec2(0.0, px.y));
		float n_diff = max(length(n_c - n_r), length(n_c - n_u));
		float edge_n = smoothstep(normal_threshold, normal_threshold * 1.9, n_diff);

		float dist_fade = 1.0 - smoothstep(max_distance * 0.55, max_distance, d_c);
		float edge = max(edge_d, edge_n * 0.55) * dist_fade;

		ALBEDO = outline_color.rgb;
		ALPHA = clamp(edge * outline_color.a, 0.0, 1.0);
	}
}

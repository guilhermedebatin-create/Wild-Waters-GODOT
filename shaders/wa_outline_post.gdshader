shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest;

uniform vec4 outline_color : source_color = vec4(0.18, 0.11, 0.08, 1.0);
uniform float edge_strength : hint_range(0.0, 1.0) = 0.84;
uniform float depth_threshold : hint_range(0.0005, 0.05) = 0.0065;
uniform float normal_threshold : hint_range(0.05, 1.5) = 0.38;
uniform float outline_thickness : hint_range(0.5, 2.5) = 1.15;

void vertex() {
	// Reverse-Z fullscreen quad: far plane clip-space z = 1.0 in Godot 4
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float linearize_depth(float raw_d, mat4 inv_proj, vec2 uv) {
	vec4 view_pos = inv_proj * vec4(uv * 2.0 - 1.0, raw_d, 1.0);
	return -view_pos.z / max(view_pos.w, 0.00001);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = (1.0 / VIEWPORT_SIZE) * outline_thickness;

	float d_c = linearize_depth(texture(depth_tex, uv).r, INV_PROJECTION_MATRIX, uv);
	float d_l = linearize_depth(texture(depth_tex, uv + vec2(-px.x, 0.0)).r, INV_PROJECTION_MATRIX, uv + vec2(-px.x, 0.0));
	float d_r = linearize_depth(texture(depth_tex, uv + vec2( px.x, 0.0)).r, INV_PROJECTION_MATRIX, uv + vec2( px.x, 0.0));
	float d_u = linearize_depth(texture(depth_tex, uv + vec2(0.0, -px.y)).r, INV_PROJECTION_MATRIX, uv + vec2(0.0, -px.y));
	float d_d = linearize_depth(texture(depth_tex, uv + vec2(0.0,  px.y)).r, INV_PROJECTION_MATRIX, uv + vec2(0.0,  px.y));

	float d_grad = max(max(abs(d_l - d_c), abs(d_r - d_c)), max(abs(d_u - d_c), abs(d_d - d_c))) / max(d_c, 0.35);

	vec3 n_c = texture(normal_tex, uv).xyz * 2.0 - 1.0;
	vec3 n_l = texture(normal_tex, uv + vec2(-px.x, 0.0)).xyz * 2.0 - 1.0;
	vec3 n_r = texture(normal_tex, uv + vec2( px.x, 0.0)).xyz * 2.0 - 1.0;
	vec3 n_u = texture(normal_tex, uv + vec2(0.0, -px.y)).xyz * 2.0 - 1.0;
	vec3 n_d = texture(normal_tex, uv + vec2(0.0,  px.y)).xyz * 2.0 - 1.0;

	float n_grad = max(max(length(n_l - n_c), length(n_r - n_c)), max(length(n_u - n_c), length(n_d - n_c)));

	// Fade outline gently across distant canyon cliffs
	float sky_mask = 1.0 - smoothstep(140.0, 260.0, d_c);
	float depth_edge = smoothstep(depth_threshold, depth_threshold * 3.0, d_grad);
	float normal_edge = smoothstep(normal_threshold, normal_threshold * 2.1, n_grad);
	float edge = clamp(max(depth_edge, normal_edge * 0.72) * sky_mask, 0.0, 1.0) * edge_strength;

	// Subtle warm vignette framing via alpha blend so transparent water renders cleanly underneath
	vec2 vig_uv = uv * (1.0 - uv.yx);
	float vig = pow(clamp(vig_uv.x * vig_uv.y * 16.0, 0.0, 1.0), 0.14);
	float vig_alpha = (1.0 - vig) * 0.12;

	ALBEDO = mix(vec3(0.05, 0.03, 0.02), outline_color.rgb, clamp(edge * 4.0, 0.0, 1.0));
	ALPHA = clamp(max(edge, vig_alpha), 0.0, 1.0);
}

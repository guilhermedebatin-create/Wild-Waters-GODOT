shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest;

uniform vec4 outline_color : source_color = vec4(0.22, 0.16, 0.24, 1.0);
uniform float edge_strength : hint_range(0.0, 1.0) = 0.62;
uniform float depth_threshold : hint_range(0.0005, 0.05) = 0.0085;
uniform float normal_threshold : hint_range(0.05, 1.5) = 0.44;
uniform float outline_thickness : hint_range(0.5, 2.5) = 0.85;
uniform float ps1_mode : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float linearize_depth(float raw_d, mat4 inv_proj, vec2 uv) {
	vec4 view_pos = inv_proj * vec4(uv * 2.0 - 1.0, raw_d, 1.0);
	return -view_pos.z / max(view_pos.w, 0.00001);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float thick = mix(outline_thickness, 1.25, ps1_mode);
	vec2 px = (1.0 / VIEWPORT_SIZE) * thick;

	float d_c = linearize_depth(texture(depth_tex, uv).r, INV_PROJECTION_MATRIX, uv);
	float d_l = linearize_depth(texture(depth_tex, uv + vec2(-px.x, 0.0)).r, INV_PROJECTION_MATRIX, uv + vec2(-px.x, 0.0));
	float d_r = linearize_depth(texture(depth_tex, uv + vec2( px.x, 0.0)).r, INV_PROJECTION_MATRIX, uv + vec2( px.x, 0.0));
	float d_u = linearize_depth(texture(depth_tex, uv + vec2(0.0, -px.y)).r, INV_PROJECTION_MATRIX, uv + vec2(0.0, -px.y));
	float d_d = linearize_depth(texture(depth_tex, uv + vec2(0.0,  px.y)).r, INV_PROJECTION_MATRIX, uv + vec2(0.0,  px.y));

	float d_grad = max(max(abs(d_l - d_c), abs(d_r - d_c)), max(abs(d_u - d_c), abs(d_d - d_c))) / max(d_c, 0.45);

	vec3 n_c = texture(normal_tex, uv).xyz * 2.0 - 1.0;
	vec3 n_l = texture(normal_tex, uv + vec2(-px.x, 0.0)).xyz * 2.0 - 1.0;
	vec3 n_r = texture(normal_tex, uv + vec2( px.x, 0.0)).xyz * 2.0 - 1.0;
	vec3 n_u = texture(normal_tex, uv + vec2(0.0, -px.y)).xyz * 2.0 - 1.0;
	vec3 n_d = texture(normal_tex, uv + vec2(0.0,  px.y)).xyz * 2.0 - 1.0;

	float n_grad = max(max(length(n_l - n_c), length(n_r - n_c)), max(length(n_u - n_c), length(n_d - n_c)));

	float sky_mask = 1.0 - smoothstep(130.0, 240.0, d_c);
	float depth_edge = smoothstep(depth_threshold, depth_threshold * 2.8, d_grad);
	float normal_edge = smoothstep(normal_threshold, normal_threshold * 2.0, n_grad);
	float edge = clamp(max(depth_edge, normal_edge * 0.65) * sky_mask, 0.0, 1.0) * mix(edge_strength, 0.82, ps1_mode);
	// A leitura das formas submersas é mais suave que a silhueta em terra.
	vec4 view_pos = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, texture(depth_tex, uv).r, 1.0);
	view_pos /= max(view_pos.w, 0.00001);
	float world_y = (INV_VIEW_MATRIX * view_pos).y;
	float submerged = 1.0 - smoothstep(-0.35, 0.05, world_y);
	edge *= mix(1.0, 0.22, submerged);

	vec2 vig_uv = uv * (1.0 - uv.yx);
	float vig = pow(clamp(vig_uv.x * vig_uv.y * 16.0, 0.0, 1.0), 0.14);
	float vig_alpha = (1.0 - vig) * mix(0.08, 0.14, ps1_mode);

	ALBEDO = mix(vec3(0.08, 0.06, 0.10), outline_color.rgb, clamp(edge * 4.0, 0.0, 1.0));
	ALPHA = clamp(max(edge, vig_alpha), 0.0, 1.0);
}

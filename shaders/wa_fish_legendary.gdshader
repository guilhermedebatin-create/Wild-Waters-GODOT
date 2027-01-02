shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D metal_rough_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 base_color : source_color = vec4(1.0);
uniform vec4 tint_mult : source_color = vec4(1.0);
uniform vec2 uv_scale = vec2(1.0);
uniform vec2 uv_offset = vec2(0.0);
uniform float roughness_factor = 1.0;
uniform float metallic_factor = 1.0;
uniform float normal_depth = 1.0;
uniform float z_min = 0.0;
uniform float z_span = 16383.0;
uniform float swim_time = 0.0;
uniform float flex_amp = 0.072;
uniform float flex_freq = 1.0;
uniform float flex_phase = 0.0;

float swim_wave(float tail, float phase) {
	float bend = smoothstep(0.16, 1.0, tail);
	return sin(phase - tail * 5.2) * bend;
}

void vertex() {
	float tail = clamp(1.0 - (VERTEX.z - z_min) / z_span, 0.0, 1.0);
	float phase = swim_time * flex_freq + flex_phase;
	float amplitude = flex_amp * 0.62;
	float slope = (swim_wave(tail + 0.001, phase) - swim_wave(tail - 0.001, phase)) / 0.002;
	VERTEX.x += swim_wave(tail, phase) * z_span * amplitude;
	NORMAL = normalize(vec3(NORMAL.x, NORMAL.y, NORMAL.z + slope * amplitude * NORMAL.x));
}

void fragment() {
	vec2 uv = UV * uv_scale + uv_offset;
	vec4 base = texture(albedo_tex, uv) * base_color;
	vec3 mr = texture(metal_rough_tex, uv).rgb;
	ALBEDO = base.rgb * tint_mult.rgb;
	ROUGHNESS = clamp(mr.g * roughness_factor, 0.04, 1.0);
	METALLIC = clamp(mr.b * metallic_factor, 0.0, 1.0);
	NORMAL_MAP = texture(normal_tex, uv).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
}

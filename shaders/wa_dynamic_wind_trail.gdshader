// Adaptado de Dynamic Wind Trail With Loops, dip, CC0.
// https://godotshaders.com/shader/dynamic-wind-trail-with-loops/
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 wind_color : source_color = vec4(0.93, 0.86, 0.69, 0.24);
uniform float radius = 0.025;
uniform float wave_height = 0.18;
instance uniform float trail_length = 4.0;
instance uniform float curl = 0.0;
instance uniform float phase = 0.0;
instance uniform float life_fade = 1.0;
varying float trail_alpha;

void vertex() {
	// A malha fornece a coordenada longitudinal e o vetor radial do tubo.
	float t = VERTEX.x;
	vec2 radial = VERTEX.yz;
	float taper = pow(max(0.0, sin(PI * t)), 0.7);
	float wave = sin(t * TAU * 1.2 + TIME * 1.5 + phase);
	float loop_angle = t * TAU * 1.35 + phase;
	vec3 center = vec3(
		t * trail_length + curl * sin(loop_angle) * taper,
		wave * wave_height + curl * cos(loop_angle) * taper,
		cos(t * TAU + phase) * wave_height * 0.55
	);
	VERTEX = center + vec3(0.0, radial.x, radial.y) * radius * taper;
	trail_alpha = taper * life_fade;
}

void fragment() {
	ALBEDO = wind_color.rgb;
	ALPHA = wind_color.a * trail_alpha;
}

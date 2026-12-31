shader_type sky;

uniform vec4 sky_top : source_color = vec4(0.22, 0.50, 0.84, 1.0);
uniform vec4 sky_horizon : source_color = vec4(0.86, 0.85, 0.78, 1.0);
uniform vec4 ground_tint : source_color = vec4(0.42, 0.29, 0.25, 1.0);
uniform vec3 sun_direction = vec3(0.0, 0.7, -0.7);
uniform vec3 moon_direction = vec3(0.0, 0.5, 0.86);
uniform float sun_visibility = 1.0;
uniform float moon_visibility = 0.0;
uniform float night_factor = 0.0;
uniform float drift = 1.0;
uniform float cloud_amount = 0.35;

float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(p));
	uint v = q.x * 1597334677u + q.y * 3812015801u;
	v = (v ^ (v >> 16u)) * 2246822519u;
	return float(v ^ (v >> 13u)) / 4294967295.0;
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float elev = clamp(d.y, 0.0, 1.0);
	vec3 col = mix(sky_horizon.rgb, sky_top.rgb, pow(elev, 0.55));
	col = mix(col, ground_tint.rgb, 1.0 - smoothstep(-0.20, 0.0, d.y));
	float sd = clamp(dot(d, normalize(sun_direction)), -1.0, 1.0);
	float sun_disc = smoothstep(0.9986, 0.9990, sd);
	float sun_halo = pow(max(sd, 0.0), 32.0) * 0.25 + pow(max(sd, 0.0), 260.0) * 0.28;
	col += vec3(1.0, 0.76, 0.43) * sun_visibility * (sun_halo + sun_disc * 1.8);
	float md = clamp(dot(d, normalize(moon_direction)), -1.0, 1.0);
	float moon_disc = smoothstep(0.9980, 0.9985, md);
	float craters = noise2(d.xz * 180.0) * 0.65 + noise2(d.xy * 320.0) * 0.35;
	col += moon_visibility * (vec3(0.62, 0.76, 1.0) * pow(max(md, 0.0), 55.0) * 0.12
		+ vec3(0.82, 0.88, 1.0) * moon_disc * mix(0.65, 1.0, craters));
	vec2 sphere_uv = vec2(atan(d.z, d.x) / 6.2831853, asin(clamp(d.y, -1.0, 1.0)) / 3.1415926);
	vec2 cell = sphere_uv * vec2(850.0, 425.0);
	float star_seed = hash(floor(cell));
	float star = (1.0 - smoothstep(0.02, 0.15, length(fract(cell) - vec2(0.5)))) * step(0.984, star_seed);
	col += vec3(0.8, 0.87, 1.0) * star * night_factor * smoothstep(0.04, 0.22, d.y);
	vec2 uv = d.xz / (max(d.y, 0.0) + 0.22);
	uv *= vec2(1.8, 3.8);
	uv += vec2(0.009,0.003)*TIME*drift;
	float n = noise2(uv * 1.4) * 0.60 + noise2(uv * 3.1 + 7.0) * 0.27 + noise2(uv * 6.7) * 0.13;
	float cloud = smoothstep(0.53, 0.78, n) * cloud_amount * smoothstep(0.02, 0.22, d.y);
	vec3 cloud_col = mix(sky_horizon.rgb, vec3(1.0, 0.92, 0.79), 0.65 * (1.0 - night_factor));
	COLOR = mix(col, cloud_col, cloud * (1.0 - 0.65*max(moon_disc,sun_disc)));
}

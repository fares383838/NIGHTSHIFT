shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D shore_lights : filter_linear, repeat_disable;
uniform vec4 shore_lines;
uniform vec2 shore_width;
uniform bool mobile = false;
varying vec3 world_pos;

// Deep harbour swell, with spatial derivatives in metres for both displacement and lighting.
vec3 swell(vec2 p, float t) {
	vec2 k1 = vec2(0.063, 0.044);
	vec2 k2 = vec2(-0.047, 0.119);
	float a = dot(p, k1) - t * 0.85;
	float b = dot(p, k2) - t * 1.13;
	return vec3(0.105 * sin(a) + 0.047 * sin(b), 0.105 * cos(a) * k1 + 0.047 * cos(b) * k2);
}

vec2 wavelet(vec2 p, vec2 k, float amplitude, float speed, float phase) {
	float u = dot(p, k);
	float resolved = 1.0 - smoothstep(0.8, 3.1, fwidth(u));
	return resolved * amplitude * k * cos(u - TIME * speed + phase);
}

float random_cell(vec2 cell) {
	vec3 h = fract(vec3(cell.xyx) * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

float wind_field(vec2 q) {
	vec2 cell = floor(q);
	vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(random_cell(cell), random_cell(cell + vec2(1, 0)), f.x),
		mix(random_cell(cell + vec2(0, 1)), random_cell(cell + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	if (!mobile) {
		// Concentrate the authored grid around the channel. Far corners stay 24 km away.
		VERTEX.xz *= 0.060 + 0.940 * pow(abs(VERTEX.xz) / 24000.0, vec2(2.8));
		vec2 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
		VERTEX.y += swell(p, TIME).x;
	}
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 harbor_reflections(vec3 ray, vec2 broad, vec2 ripple) {
	vec3 reflected_light = vec3(0.0);
	for (int band = 0; band < 4; band++) {
		float distance_to_shore = (shore_lines[band] - world_pos.z) / ray.z;
		if (distance_to_shore > 6.0 && distance_to_shore < 2900.0) {
			vec3 impact = world_pos + ray * distance_to_shore;
			float shift = (broad.x * 8.0 + ripple.x * 13.0) * sqrt(distance_to_shore / 500.0);
			float x = (impact.x + shift - shore_width.x) / shore_width.y;
			if (x > 0.0 && x < 1.0) {
				float y = (float(band) + 0.5) / 4.0;
				vec4 light = texture(shore_lights, vec2(x, y));
				float elevation = max(0.0, impact.y - world_pos.y);
				float extent = light.a * 220.0;
				float vertical = (1.0 - smoothstep(extent * 0.29, extent + 6.0, elevation)) * smoothstep(0.0, 4.0, extent);
				float highlight = clamp(0.77 + ripple.x * 1.10 + ripple.y * 0.56, 0.12, 1.0);
				float range_fade = 1.0 - smoothstep(2400.0, 2900.0, distance_to_shore);
				reflected_light += light.rgb * vertical * highlight * exp(-distance_to_shore * 0.00066) * range_fade;
			}
		}
	}
	return reflected_light;
}

void fragment() {
	vec2 p = world_pos.xz;
	vec2 fetch = vec2(wind_field(p * 0.041 + vec2(TIME * 0.007, 19.42)),
			wind_field(p * 0.054 + vec2(56.8, -TIME * 0.009)));
	vec2 wind_p = p + fetch * 13.0;
	vec2 swell_gradient = swell(p, TIME).yz;
	vec2 broad = wavelet(wind_p, vec2(0.52, 0.31), 0.038, 2.41, 0.72)
		+ wavelet(wind_p, vec2(0.36, -0.64), 0.027, 2.70, 1.09);
	float wind = 0.62 + 0.24 * sin(dot(p, vec2(0.018, 0.023)) - TIME * 0.13)
		+ 0.14 * cos(dot(p, vec2(0.063, -0.031)) + TIME * 0.23);
	vec2 ripple = wavelet(wind_p, vec2(2.4, 4.8), 0.011, 7.4, 0.12)
		+ wavelet(wind_p, vec2(-3.9, 2.3), 0.008, 6.7, 1.6)
		+ wavelet(wind_p, vec2(4.3, 9.7), 0.004, 10.2, 2.87);
	vec3 eye = CAMERA_POSITION_WORLD - world_pos;
	vec3 view_world = normalize(eye);
	float near_water = 1.0 - smoothstep(140.0, 950.0, length(eye));
	float angle = pow(1.0 - clamp(view_world.y, 0.0, 1.0), 3.0);
	float variation = 0.95 + (broad.x * 0.24 + ripple.x * 0.16) * near_water;
	ALBEDO = mix(vec3(0.011, 0.014, 0.031), vec3(0.027, 0.029, 0.072), angle) * variation;
	vec2 slope = swell_gradient + broad + ripple * wind;
	vec3 water_normal = normalize(vec3(-slope.x, 1.0, -slope.y));
	NORMAL = normalize(mat3(VIEW_MATRIX) * water_normal);
	ROUGHNESS = mix(0.129, 0.178, angle) + broad.y * 0.044;
	SPECULAR = 0.42;
	vec3 reflection_normal = normalize(vec3(-slope.x * 0.4, 1.0, -slope.y * 0.4));
	vec3 reflected_ray = reflect(-view_world, reflection_normal);
	if (!mobile && abs(reflected_ray.z) > 0.015) {
		float chop = sin(dot(wind_p, vec2(0.048, 0.34)) + fetch.y * 5.4 + TIME * 0.42);
		float strip = mix(0.42, 0.90, smoothstep(-0.68, 0.73, chop)) * mix(0.59, 1.13, fetch.x);
		EMISSION = harbor_reflections(reflected_ray, broad, ripple) * angle * strip * 0.37;
	}
}

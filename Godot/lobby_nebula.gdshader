shader_type sky;

uniform sampler2D dust : filter_linear_mipmap_anisotropic, repeat_enable;

float random_grid(vec2 cell) {
	vec3 hash = fract(vec3(cell.xyx) * vec3(0.1031, 0.1079, 0.0973));
	hash += dot(hash, hash.yzx + 33.33);
	return fract((hash.x + hash.y) * hash.z);
}

vec3 star_field(vec2 uv, float density, float threshold, float amount, bool twinkle) {
	vec2 grid = uv * density;
	vec2 cell = floor(grid);
	float seed = random_grid(cell);
	vec2 location = vec2(random_grid(cell + 63.27), random_grid(cell - 35.49));
	location = mix(vec2(0.19), vec2(0.81), location);
	float point = length(fract(grid) - location);
	float falloff = mix(0.033, 0.108, pow(seed, 18.0));
	float pixel = max(length(dFdx(grid)), length(dFdy(grid)));
	float filtered_radius = max(falloff, pixel * 0.71);
	float energy = min(1.0, (falloff * falloff) / (filtered_radius * filtered_radius));
	float star = (1.0 - smoothstep(0.0, filtered_radius, point)) * step(threshold, seed);
	float scintillation = twinkle ? 0.88 + 0.12 * sin(TIME * (1.2 + 2.9 * location.x) + location.y * 37.0) : 1.0;
	vec3 tint = mix(vec3(0.48, 0.61, 1.0), vec3(1.0, 0.65, 0.82), location.x);
	return tint * (star * energy * scintillation * mix(0.36, 1.0, location.y) * amount);
}

vec3 nebula(vec2 uv, float outer) {
	float side = uv.x;
	float height = uv.y;
	vec2 flow = vec2(side * 0.52 + height * 0.68, height * 1.23 - side * 0.37);
	vec2 warp = vec2(texture(dust, flow * 0.76 + vec2(0.17, 0.61)).r,
		texture(dust, flow * 0.87 + vec2(0.72, 0.11)).r) - vec2(0.5);
	flow += warp * vec2(0.10, 0.046);
	float mass = texture(dust, flow).r;
	float wisps = texture(dust, flow * 2.1 + vec2(0.45, 0.19)).r;
	float knots = texture(dust, flow * 4.5 + vec2(0.66, 0.32)).r;
	float residue = pow(clamp(mass * 0.50 + wisps * 0.32 + knots * 0.18, 0.0, 1.0), 2.3);
	float band = height - (0.065 + side * 0.25 + (mass - 0.5) * 0.13);
	vec2 lane_distance = vec2(band * 7.6, (side - 0.18) * 1.72);
	vec2 core_distance = vec2((side - 0.055) * 4.6, (height - 0.026) * 11.0);
	float lane = exp(-dot(lane_distance, lane_distance));
	float core = exp(-dot(core_distance, core_distance));
	float dust_lane = mix(0.38, 1.0, smoothstep(0.31, 0.67, wisps));
	return outer * residue * vec3(0.20, 0.050, 0.33)
		+ lane * residue * dust_lane * vec3(0.78, 0.132, 0.58)
		+ core * (0.11 + residue) * vec3(0.94, 0.29, 0.56);
}

void sky() {
	vec3 bearing = normalize(vec3(-0.735, 0.0, -0.679));
	vec3 across = vec3(-bearing.z, 0.0, bearing.x);
	float side = atan(dot(EYEDIR, across), dot(EYEDIR, bearing));
	float height = asin(clamp(EYEDIR.y, -1.0, 1.0));
	vec2 uv = vec2(side, height);
	float outer = exp(-dot(vec2((side - 0.13) * 1.63, (height - 0.11) * 3.4),
		vec2((side - 0.13) * 1.63, (height - 0.11) * 3.4)));
	vec3 color = mix(vec3(0.004, 0.006, 0.017), vec3(0.029, 0.013, 0.058), outer);
	float horizon = exp(-pow(height / 0.058, 2.0));
	color += horizon * mix(vec3(0.010, 0.015, 0.039), vec3(0.032, 0.023, 0.067), outer);
	vec3 cloud = nebula(uv, outer);
	if (AT_CUBEMAP_PASS) {
		// Match the visible sky's orientation. Only the larger, dimmer stellar
		// highlights enter specular IBL so the roughness mips remain stable.
		COLOR = color + cloud * 0.72 + outer * vec3(0.10, 0.038, 0.14) + vec3(0.022, 0.017, 0.033);
		COLOR += star_field(uv, 58.0, 0.71, 0.32, false);
		COLOR += star_field(uv, 28.0, 0.94, 0.54, false);
	} else {
		color += cloud;
		float star_visibility = 1.0 - 0.73 * horizon;
		color += star_field(uv, 155.0, 0.27, 0.29, false) * star_visibility;
		color += star_field(uv, 58.0, 0.71, 0.95, true) * star_visibility;
		color += star_field(uv, 28.0, 0.94, 1.48, true) * star_visibility;
		COLOR = color;
	}
}

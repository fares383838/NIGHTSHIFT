shader_type spatial;
render_mode cull_disabled;

uniform vec4 base : source_color = vec4(0.57, 0.60, 0.59, 1.0);
uniform sampler2D speckle : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool mobile = false;
uniform bool barrier_skin = false;

varying vec3 world_point;
varying vec3 world_normal;

vec2 random_pair(float seed) {
	return fract(sin(vec2(17.13, 43.77) * seed + vec2(2.26, 9.66)) * 4567.83);
}

float noise_sample(vec2 coordinate, bool output_srgb) {
	float value = texture(speckle, coordinate).r;
	float encoded = output_srgb ? value : sqrt(max(value, 0.0)) + 0.013;
	return clamp((encoded - 0.061) * 7.1, 0.0, 1.0);
}

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 surface_normal = normalize(world_normal);
	vec2 direction = normalize(vec2(0.59, 0.77));
	vec2 concrete_uv = vec2(dot(world_point.xz, direction), world_point.y);
	if (barrier_skin) {
		concrete_uv = UV;
	} else if (abs(surface_normal.y) > 0.79) {
		concrete_uv = world_point.xz;
	}
	float footprint = length(fwidth(concrete_uv));
	float weather = noise_sample(concrete_uv * vec2(0.20, 0.17), OUTPUT_IS_SRGB);
	float aggregate = noise_sample(concrete_uv * 2.75, OUTPUT_IS_SRGB);
	float pores = noise_sample(concrete_uv * 11.0 + vec2(0.61, 0.27), OUTPUT_IS_SRGB);
	float streak = noise_sample(concrete_uv * vec2(0.83, 0.047) + vec2(0.69, 0.12), OUTPUT_IS_SRGB);
	float fine = 1.0 - smoothstep(0.012, 0.16, footprint);
	float vertical = 1.0 - abs(surface_normal.y);
	float runoff = smoothstep(0.33, 0.72, streak) * vertical;
	vec3 color = base.rgb * mix(vec3(0.70, 0.72, 0.75), vec3(1.03, 1.02, 0.98), weather);
	color *= (0.88 + aggregate * 0.24 + (pores - 0.5) * 0.16 * fine) * (1.0 - runoff * 0.28);
	float relief = aggregate * 0.0016 + (pores - 0.5) * 0.0011 * fine;
	float ao = 1.0 - runoff * 0.12;
	float abrasion = 0.0;
	if (barrier_skin) {
		float station = UV.x;
		float height = UV.y;
		float section = floor((station + 3.0) / 6.0);
		float local_x = mod(station + 3.0, 6.0);
		float join_distance = min(local_x, 6.0 - local_x);
		float joint = 1.0 - smoothstep(0.010, 0.023 + 0.26 * footprint, join_distance);
		joint *= 1.0 - smoothstep(0.11, 0.29, footprint);
		float broken_edge = smoothstep(0.57, 0.87, pores) * (1.0 - smoothstep(0.022, 0.071, join_distance));
		float dirt = (1.0 - smoothstep(0.10, 0.46 + weather * 0.14, height)) * (0.22 + 0.24 * streak);
		vec2 damage = random_pair(section + 37.0 * step(0.0, surface_normal.z) + 7.51);
		float damage_x = local_x - mix(0.77, 5.23, damage.x);
		float damaged_height = height - mix(0.43, 0.67, damage.y);
		float grazed = 1.0 - smoothstep(0.49, 1.0, abs(damage_x / mix(0.38, 1.25, damage.x)));
		grazed *= 1.0 - smoothstep(0.028, 0.11, abs(damaged_height - damage_x * 0.019));
		grazed *= step(0.73, damage.y) * vertical;
		float scratches = noise_sample(vec2(station * 0.88, height * 19.5) + damage, OUTPUT_IS_SRGB);
		abrasion = grazed * smoothstep(0.23, 0.58, scratches + aggregate * 0.17);
		float fresh_aggregate = grazed * smoothstep(0.56, 0.85, pores) * fine;
		color *= 1.0 - dirt - joint * 0.48 - abrasion * 0.57 + broken_edge * 0.14;
		color = mix(color, base.rgb * 1.14, fresh_aggregate * 0.43);
		relief -= joint * 0.0012 + fresh_aggregate * 0.0008;
		ao *= 1.0 - joint * 0.34 - dirt * 0.23 - abrasion * 0.18;
	}
	ALBEDO = color;
	AO = clamp(ao, 0.37, 1.0);
	ROUGHNESS = clamp(0.81 + aggregate * 0.12 - runoff * 0.24 + abrasion * 0.13, 0.52, 0.98);
	SPECULAR = 0.33 + runoff * 0.12 - abrasion * 0.07;
	if (!mobile) {
		vec3 position_x = dFdx(VERTEX);
		vec3 position_y = dFdy(VERTEX);
		vec3 row_x = cross(position_y, NORMAL);
		vec3 row_y = cross(NORMAL, position_x);
		float determinant = dot(position_x, row_x);
		if (abs(determinant) > 1e-12) {
			NORMAL = normalize(abs(determinant) * NORMAL - sign(determinant) *
				(row_x * dFdx(relief) + row_y * dFdy(relief)));
		}
	}
}

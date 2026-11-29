shader_type spatial;
render_mode cull_disabled;

uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 zinc : source_color = vec4(0.70, 0.74, 0.76, 1.0);
uniform bool continuous = false;
varying vec3 rail_pos;
varying vec3 world_pos;

void vertex() {
	rail_pos = VERTEX;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 zinc_cell(vec2 cell) {
	return fract(sin(vec2(dot(cell, vec2(37.17, 21.37)), dot(cell, vec2(78.71, 91.63)))) * 43758.54);
}

// Sparkles are cast in relatively broad galvanized flakes, not isolated white dots.
vec2 zinc_flakes(vec2 point) {
	vec2 cell = floor(point);
	vec2 local = fract(point);
	float near_dist = 2.0;
	float next_dist = 2.0;
	float tone = 0.5;
	for (int row = -1; row <= 1; row++) {
		for (int column = -1; column <= 1; column++) {
			vec2 neighbor = vec2(float(column), float(row));
			vec2 random = zinc_cell(cell + neighbor);
			vec2 offset = neighbor + mix(vec2(0.15), vec2(0.85), random) - local;
			float distance_sq = dot(offset, offset);
			if (distance_sq < near_dist) {
				next_dist = near_dist;
				near_dist = distance_sq;
				tone = random.x;
			} else {
				next_dist = min(next_dist, distance_sq);
			}
		}
	}
	return vec2(tone, smoothstep(0.015, 0.19, next_dist - near_dist));
}

void fragment() {
	vec2 coordinates = continuous ? UV : vec2(world_pos.x + 0.82 * world_pos.z, rail_pos.y);
	vec2 grain_uv = coordinates * vec2(1.55, 5.3);
	float speckle = texture(grain, grain_uv).r;
	float lip = smoothstep(0.121, 0.178, abs(coordinates.y));
	float overlaps = continuous ? 0.0 : smoothstep(3.89, 4.0, abs(rail_pos.z));
	float seam_visibility = 1.0 - smoothstep(0.06, 0.26, fwidth(rail_pos.z));
	float stain = texture(grain, coordinates * vec2(0.24, 0.64)).g;
	float runoff = smoothstep(0.34, 0.68, texture(grain, coordinates * vec2(9.2, 0.51)).r);
	float age = mix(0.68, 1.05, smoothstep(0.17, 0.68, stain));
	ALBEDO = zinc.rgb * (age + speckle * 0.22 - overlaps * seam_visibility * 0.20);
	METALLIC = mix(0.92, 0.76, lip);
	ROUGHNESS = clamp(0.18 + speckle * 0.17 + lip * 0.13 + overlaps * 0.05, 0.16, 0.48);
	SPECULAR = 0.58;
	if (continuous) {
		vec2 cells = coordinates * vec2(47.0, 38.0);
		vec2 cell_width = fwidth(cells);
		float sharp_detail = 1.0 - smoothstep(0.33, 1.25, max(cell_width.x, cell_width.y));
		vec2 flakes = zinc_flakes(cells);
		float texture_cut = texture(grain, coordinates * vec2(0.78, 38.0)).r;
		float salt_track = runoff * (1.0 - smoothstep(-0.17, 0.04, coordinates.y)) * 0.43;
		ALBEDO *= mix(vec3(0.93, 0.95, 1.01), vec3(1.09, 1.07, 1.00), flakes.x * sharp_detail);
		ALBEDO *= 1.0 - (1.0 - flakes.y) * sharp_detail * 0.065;
		ALBEDO = mix(ALBEDO, zinc.rgb * vec3(0.34, 0.29, 0.25), salt_track);
		ROUGHNESS = clamp(ROUGHNESS + salt_track * 0.32 - runoff * 0.105 + (flakes.x - 0.5) * 0.10 * sharp_detail, 0.12, 0.60);
		METALLIC = mix(METALLIC - lip * 0.07, 0.54, salt_track);
		CLEARCOAT = 0.34 + runoff * 0.27;
		CLEARCOAT_ROUGHNESS = 0.11 + salt_track * 0.10;
		float bump = ((flakes.y * 0.55 + texture_cut * 0.45) - 0.5) * 0.00037;
		vec3 dx = dFdx(VERTEX);
		vec3 dy = dFdy(VERTEX);
		vec3 tangent_x = cross(dy, NORMAL);
		vec3 tangent_y = cross(NORMAL, dx);
		float area = dot(dx, tangent_x);
		if (abs(area) > 1e-10) {
			vec3 gradient = sign(area) * (tangent_x * dFdx(bump) + tangent_y * dFdy(bump));
			NORMAL = normalize(abs(area) * NORMAL - gradient * sharp_detail);
		}
	}
}

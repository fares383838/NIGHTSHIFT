shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 tint : source_color = vec4(1.0, 0.10, 0.062, 1.0);
uniform float energy : hint_range(0.0, 32.0) = 0.0;
uniform bool sequential = false;
uniform float phase : hint_range(0.0, 1.0) = 0.0;

varying vec3 optical_position;

void vertex() {
	optical_position = VERTEX;
}

float prism_height(vec2 cell) {
	vec2 ridges = abs(fract(cell) - 0.5);
	float split = clamp(1.0 - ridges.x * 2.0, 0.0, 1.0);
	return split * (0.68 + (1.0 - ridges.y * 2.0) * 0.32);
}

void fragment() {
	// Individual flutes and molded facets stay perpendicular to the lamp's plane.
	vec2 glass = vec2(optical_position.x + optical_position.z * 0.38, optical_position.y);
	vec2 cells = glass * vec2(900.0, 515.0);
	vec2 footprint = fwidth(cells);
	float detail = 1.0 - smoothstep(0.38, 0.95, max(footprint.x, footprint.y));
	float relief = prism_height(cells);
	float glints = prism_height(cells * vec2(2.0, 1.0) + vec2(0.24, 0.12));

	// The profile is evaluated in physical units. Surface gradients keep it aligned to the actual lens curvature.
	vec3 reference_normal = normalize(NORMAL);
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec3 dx = cross(py, reference_normal);
	vec3 dy = cross(reference_normal, px);
	float area = dot(px, dx);
	float height = relief * 0.00024;
	vec3 bump = (dx * dFdx(height) + dy * dFdy(height)) * sign(area);
	if (abs(area) > 0.00000000001) {
		NORMAL = normalize(reference_normal * abs(area) - bump * detail);
	}

	float lit = 1.0;
	if (sequential) {
		// Each emitter carries a constant onset in UV.x. At phase 0 all segments are off.
		lit = step(0.0001, phase) * step(UV.x, phase);
	}
	float facing = clamp(abs(dot(NORMAL, normalize(VIEW))), 0.0, 1.0);
	float lens_fluting = mix(0.94, 0.88 + 0.15 * mix(relief, glints, 0.31), detail);
	float beam = mix(0.79, 1.0, facing) * lens_fluting;
	ALBEDO = mix(vec3(0.021, 0.018, 0.021), tint.rgb * 0.20, 0.64);
	ROUGHNESS = 0.19 + detail * relief * 0.11;
	SPECULAR = 0.53;
	CLEARCOAT = 0.46;
	CLEARCOAT_ROUGHNESS = 0.12;
	EMISSION = tint.rgb * energy * beam * lit;
}

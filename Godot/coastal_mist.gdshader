shader_type fog;

uniform float density : hint_range(0.0, 0.05) = 0.011;
uniform vec4 violet : source_color = vec4(0.56, 0.44, 0.81, 1.0);
uniform vec4 rose : source_color = vec4(0.75, 0.43, 0.64, 1.0);
uniform vec4 harbor_blue : source_color = vec4(0.32, 0.39, 0.65, 1.0);
uniform float scatter_glow : hint_range(0.0, 0.08) = 0.018;

float hash(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 f = fract(point);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x),
		mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0)), f.x), f.y);
}

void fog() {
	// Keep the haze in low banks, soft at every edge of the volume.
	vec2 drift = WORLD_POSITION.xz * 0.012 + TIME * vec2(0.038, -0.022);
	float billow = noise(drift) * 0.70 + noise(drift * 2.23 + vec2(7.1, 2.3)) * 0.30;
	float air_layer = noise(drift * vec2(1.20, 2.28) + vec2(UVW.y * 1.38, 5.2));
	float border = min(min(UVW.x, 1.0 - UVW.x), min(UVW.z, 1.0 - UVW.z));
	float ceiling = mix(0.56, 0.82, billow);
	float layer = smoothstep(0.01, 0.18, UVW.y) * (1.0 - smoothstep(0.28, ceiling, UVW.y));
	DENSITY = density * smoothstep(0.0, 0.20, border) * layer
		* mix(0.39, 1.24, billow) * mix(0.70, 1.24, air_layer);
	vec3 upper = mix(violet.rgb, rose.rgb, smoothstep(0.24, 0.77, billow * 0.8 + air_layer * 0.2));
	ALBEDO = mix(harbor_blue.rgb, upper, smoothstep(0.12, 0.62, UVW.y + air_layer * 0.12));
	EMISSION = ALBEDO * scatter_glow;
}

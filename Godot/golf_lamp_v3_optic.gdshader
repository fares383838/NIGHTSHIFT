shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 tint : source_color = vec4(1.0, 0.02, 0.015, 1.0);
uniform float energy : hint_range(0.0, 16.0) = 0.0;
uniform bool sequential = false;
uniform float phase : hint_range(0.0, 1.0) = 0.0;
uniform bool ruby_matrix = false;

void fragment() {
	float lit = 1.0;
	if (sequential) {
		// Inboard first on both sides. A narrow, analytic transition avoids
		// shimmering when the sweep front travels across tessellated optics.
		float width = max(fwidth(UV.x), 0.003);
		lit = step(0.0001, phase) * (1.0 - smoothstep(phase, phase + width, UV.x));
	}
	float iris = 1.0;
	if (ruby_matrix) {
		// Fine square prisms, not a recurrent RGB speckle. Prefer the
		// authored optical plane when the mesh provides one. At distance the
		// surface blends back to the continuous red light-guide.
		vec2 chart = UV2;
		vec2 footprint = fwidth(chart);
		float pixel = max(footprint.x, footprint.y);
		float detail = step(0.000001, pixel) * (1.0 - smoothstep(0.30, 0.74, pixel));
		vec2 edge = abs(fract(chart) - 0.5);
		float joint = smoothstep(0.32, 0.48, max(edge.x, edge.y));
		iris -= joint * 0.21 * detail;
	}
	float front = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float beam = mix(0.76, 1.0, front) * iris;
	ALBEDO = mix(vec3(0.015, 0.013, 0.017), tint.rgb * 0.18, 0.58);
	ROUGHNESS = 0.33;
	SPECULAR = 0.45;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	CLEARCOAT = 0.20;
	CLEARCOAT_ROUGHNESS = 0.22;
#endif
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// OpenGL's LDR framebuffer saturates the red, green and blue channels
	// separately at high energies. Keep a distinct stop increase without
	// whitening the ruby guides or turning the orange sweep yellow.
	float ldr_energy = 1.36 * energy / (energy + 3.4);
	EMISSION = pow(tint.rgb, vec3(1.70)) * ldr_energy * lit * beam;
#else
	EMISSION = tint.rgb * energy * lit * beam;
#endif
}

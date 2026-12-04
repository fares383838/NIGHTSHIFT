shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
varying float shaft;

void vertex() {
	// Negative Z is the head along Basis.looking_at(velocity).
	shaft = clamp(0.5 - VERTEX.z / 0.145, 0.0, 1.0);
}

void fragment() {
	float glow = pow(shaft, 1.95);
	vec3 orange = vec3(1.,.26,.034);
	vec3 head = vec3(1.,.80,.43);
	ALBEDO = mix(orange,head,glow) * COLOR.rgb * (OUTPUT_IS_SRGB ? 1.2 : 2.45);
	ALPHA = COLOR.a * glow * (1.-.40*smoothstep(.86,1.,shaft));
}

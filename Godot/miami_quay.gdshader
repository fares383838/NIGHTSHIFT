shader_type spatial;
render_mode cull_disabled;
void fragment() {
	vec2 dist = abs(fract(UV / vec2(3.0, 4.0) + 0.5) - 0.5);
	vec2 pixel = max(fwidth(UV / vec2(3.0,4.0)), vec2(0.001));
	vec2 joint = 1.0 - smoothstep(vec2(0.0), pixel + 0.005, dist);
	float seams = max(joint.x, joint.y) / (1.0 + 8.0 * max(pixel.x,pixel.y));
	ALBEDO = mix(vec3(0.53,0.44,0.37), vec3(0.36,0.30,0.28), seams);
	ROUGHNESS = 0.88;
	SPECULAR = 0.19;
}

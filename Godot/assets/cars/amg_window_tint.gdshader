shader_type spatial;
render_mode cull_disabled;

uniform mat4 vehicle_from_mesh;
varying float height_above_road;

void vertex() {
	height_above_road = (vehicle_from_mesh * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	float window = smoothstep(0.95, 1.0, height_above_road);
	ALBEDO = mix(vec3(0.0), vec3(0.013, 0.020, 0.034), window);
	ALPHA = mix(0.25, 0.71, window);
	ROUGHNESS = mix(0.045, 0.19, window);
}

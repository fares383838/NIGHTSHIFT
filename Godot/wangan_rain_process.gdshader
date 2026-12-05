shader_type particles;
render_mode disable_force, disable_velocity;

// One bounded, camera-following box. Wrapping makes new drops available
// without spawning a new pool when rain starts or the car gains speed.
uniform vec3 half_box = vec3(9.2, 5.2, 13.4);
uniform vec3 flow = vec3(0.0, -13.6, 0.0);

float drop_random(uint n) {
	n = (n ^ (n >> 16u)) * 0x7feb352du;
	n = (n ^ (n >> 15u)) * 0x846ca68bu;
	return float((n ^ (n >> 16u)) & 0x00ffffffu) * (1.0 / 16777216.0);
}

void start() {
	uint n = NUMBER + uint(89);
	vec3 u = vec3(drop_random(n), drop_random(n + uint(313)), drop_random(n + uint(733)));
	TRANSFORM[3].xyz = (u * 2.0 - 1.0) * half_box;
	CUSTOM = vec4(u, drop_random(n + uint(1399)));
	COLOR = vec4(1.0);
}

void process() {
	TRANSFORM[3].xyz = mod(TRANSFORM[3].xyz + flow * DELTA + half_box, 2.0 * half_box) - half_box;
}

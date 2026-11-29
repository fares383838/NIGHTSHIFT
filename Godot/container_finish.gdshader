shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 finish : source_color = vec4(0.58, 0.32, 0.26, 1.0);
varying vec3 panel_position;
varying vec3 panel_normal;

void vertex() {
	panel_position = VERTEX;
	panel_normal = NORMAL;
}

void fragment() {
	float horizontal = mix(panel_position.x * 12.0, panel_position.z * 28.0, abs(panel_normal.x));
	float footprint = fwidth(horizontal);
	float detail = (1.0 - smoothstep(0.27, 0.95, footprint)) * (1.0 - abs(panel_normal.y));
	float folds = cos(horizontal * TAU) * detail;
	vec3 axis = normalize(mix(MODEL_MATRIX[0].xyz, MODEL_MATRIX[2].xyz, abs(panel_normal.x)));
	vec3 facet = (VIEW_MATRIX * vec4(axis, 0.0)).xyz;
	NORMAL = normalize(NORMAL + facet * sin(horizontal * TAU) * 0.22 * detail);
	float upper_edge = smoothstep(0.43, 0.47, abs(panel_position.y));
	float upright = max(abs(panel_position.x), abs(panel_position.z));
	float trim = max(upper_edge, smoothstep(0.45, 0.50, upright) * 0.31);
	float dirt = sin(horizontal * 0.81 + panel_position.y * 3.0) * 0.045;
	float drip = sin(horizontal * 0.57) * (1.0 - smoothstep(-0.49, -0.25, panel_position.y)) * 0.08;
	ALBEDO = finish.rgb * (0.68 + folds * 0.17 + dirt + drip + trim * 0.19);
	ROUGHNESS = 0.58 - trim * 0.18 + abs(folds) * 0.10;
	METALLIC = 0.23 + trim * 0.22;
	SPECULAR = 0.47;
}

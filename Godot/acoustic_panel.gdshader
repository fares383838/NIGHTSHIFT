shader_type spatial;

uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 panel_color : source_color = vec4(0.30, 0.41, 0.44, 1.0);
uniform vec4 frame_color : source_color = vec4(0.40, 0.48, 0.50, 1.0);
varying vec3 panel;
varying vec2 world_xz;
varying vec3 panel_normal;

void vertex() {
	panel = VERTEX;
	panel_normal = NORMAL;
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float edge = max(smoothstep(0.855, 0.885, abs(panel.y)), smoothstep(1.895, 1.935, abs(panel.z)));
	float face = abs(panel_normal.x);
	vec2 detail_uv = vec2(world_xz.x + world_xz.y * 0.78, panel.y);
	vec2 noise = texture(grain, detail_uv * vec2(1.1, 0.46)).rg;
	float ribs = 0.5 + 0.5 * cos(panel.z * 34.0);
	float rib_visibility = 1.0 - smoothstep(0.020, 0.078, fwidth(panel.z));
	float row = abs(fract((panel.y + 0.94) / 0.455) - 0.5) * 2.0;
	float seams = smoothstep(0.89, 0.98, row) * face;
	float runoff = texture(grain, detail_uv * vec2(0.72, 0.08)).r;
	float drainage = (1.0 - smoothstep(-0.92, -0.22, panel.y)) * (0.12 + noise.g * 0.27);
	vec2 holes = panel.zy * vec2(47.0, 49.0);
	holes.x += mod(floor(holes.y), 2.0) * 0.5;
	vec2 local_hole = fract(holes) - 0.5;
	float hole_area = max(fwidth(panel.z) * 47.0, fwidth(panel.y) * 49.0);
	float perforation = (1.0 - smoothstep(0.18, 0.32, length(local_hole))) *
		(1.0 - smoothstep(0.21, 0.82, hole_area)) * face * (1.0 - edge);
	float panel_variation = 0.5 + 0.5 * sin((world_xz.x + world_xz.y) * 0.018);
	vec3 oxide = mix(vec3(0.066, 0.075, 0.081), vec3(0.126, 0.104, 0.073), panel_variation);
	vec3 color = mix(panel_color.rgb, oxide, 0.32 + panel_variation * 0.24) *
		(0.76 + noise.r * 0.37 + ribs * rib_visibility * 0.095 - seams * 0.24 - drainage * 0.29);
	color *= 1.0 - 0.39 * perforation - 0.27 * smoothstep(0.44, 0.82, runoff);
	ALBEDO = mix(color, frame_color.rgb * (0.71 + noise.r * 0.31), edge);
	ROUGHNESS = mix(0.72 + perforation * 0.22, 0.39, edge) - runoff * 0.14;
	METALLIC = mix(0.29, 0.68, edge);
	SPECULAR = 0.51;

	float depth = (ribs * rib_visibility * 0.0016 - seams * 0.0019 - perforation * 0.0006) * face;
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 tangent_x = cross(dy, NORMAL);
	vec3 tangent_y = cross(NORMAL, dx);
	float det = dot(dx, tangent_x);
	if (abs(det) > 1e-11) {
		NORMAL = normalize(abs(det) * NORMAL - sign(det) * (tangent_x * dFdx(depth) + tangent_y * dFdy(depth)));
	}
}

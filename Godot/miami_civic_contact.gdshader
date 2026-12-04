shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

void fragment() {
	vec2 rim = UV*2.0-1.0;
	float shade = 1.0-smoothstep(0.06,1.0,dot(rim,rim));
	ALBEDO = vec3(.022,.032,.028);
	ALPHA = COLOR.a * shade * shade;
}

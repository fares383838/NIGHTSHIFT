shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

void vertex() {
	// Keep the lens artifact parallel to the camera horizon while the
	// physical world still occludes the source via the normal depth test.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0],
		INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = (UV-vec2(.5))*2.0;
	float tail = exp(-abs(p.x)*2.65)*(1.0-smoothstep(.68,1.00,abs(p.x)));
	float thin = exp(-abs(p.y)*14.0);
	float airy = exp(-abs(p.y)*5.5) * exp(-abs(p.x)*9.0);
	float shape = tail*thin*.64+airy*.20;
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * shape;
}

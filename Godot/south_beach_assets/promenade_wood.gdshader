shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Metre-scale grain follows the true slats instead of a stretched stock map.
// Derivative attenuation keeps distant wood grain calm in motion.
varying vec3 timber;
void vertex() { timber = VERTEX; }
void fragment() {
	vec2 xz = timber.xz;
	float gleam = sin(xz.x*78.0 + 1.8*sin(xz.y*2.7) + .65*sin(xz.y*13.0));
	float streak = sin(xz.x*216.0 + .48*sin(xz.y*6.8));
	float footprint = max(fwidth(xz.x), fwidth(xz.y)*.10);
	float detail = 1.0-smoothstep(.011,.072,footprint);
	float weather = .97 + .08*sin(xz.y*1.9+xz.x*2.8) + .044*sin(xz.y*12.7-xz.x*6.5);
	vec3 wood = COLOR.rgb * (weather + detail*(gleam*.060+streak*.028));
	ALBEDO = wood;
	EMISSION = wood * (OUTPUT_IS_SRGB ? .058 : .024);
	ROUGHNESS = .81 - .065 * detail*gleam;
	SPECULAR = .22;
}

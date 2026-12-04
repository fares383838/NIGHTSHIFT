shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, diffuse_burley, specular_schlick_ggx;

// Hero exterior glass: dielectric highlights and glazing absorption, never
// opaque metalizing or sample-screen refraction (which would add a costly pass).
uniform vec4 glass_dye : source_color = vec4(.048,.068,.093,.27);
uniform sampler2D pane_texture : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform bool has_pane_texture = false;
uniform vec2 uv_scale = vec2(1.);
uniform vec2 uv_offset = vec2(0.);
uniform bool keep_lower_band = false;
uniform mat4 vehicle_from_mesh;
varying float pane_height;

void vertex() {
	pane_height = (vehicle_from_mesh * vec4(VERTEX, 1.)).y;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float grazing = 1. - clamp(abs(dot(n,normalize(VIEW))),0.,1.);
	float g2 = grazing*grazing;
	float fresnel = g2*g2*grazing;
	vec4 pane = has_pane_texture ? texture(pane_texture,UV*uv_scale+uv_offset) : vec4(1.);
	float glass = keep_lower_band ? smoothstep(.95,1.00,pane_height) : 1.;
	// The A45 shared rear mesh includes uncoated lamp-area trim below glazing.
	vec3 absorption = glass_dye.rgb * mix(vec3(1.),pane.rgb,.28);
	float coverage = mix(.249, glass_dye.a * pane.a, glass);
	ALBEDO = mix(vec3(.002),absorption,glass);
	ALPHA = clamp(coverage + (1.-coverage)*fresnel*.47*glass,.04,.985);
	METALLIC = 0.;
	ROUGHNESS = mix(.057,.133 + glass_dye.a*.058,glass);
	SPECULAR = mix(.31,.52,glass);
}

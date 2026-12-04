shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;
uniform int career_finish = 0;
uniform vec4 base_color : source_color;
uniform sampler2D albedo_texture : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D ao_texture : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 ao_channel = vec4(1.0,0.0,0.0,0.0);
uniform vec2 uv_scale = vec2(1.0);
uniform vec2 uv_offset = vec2(0.0);

void fragment() {
	vec2 uv = UV * uv_scale + uv_offset;
	vec3 pigment = base_color.rgb * texture(albedo_texture,uv).rgb;
	float facing=clamp(dot(normalize(NORMAL),normalize(VIEW)),0.0,1.0);
	ALBEDO = max(vec3(0.003),pigment);
	METALLIC = OUTPUT_IS_SRGB ? .23 : .30;
	ROUGHNESS = OUTPUT_IS_SRGB ? .33 : .30;
	SPECULAR = 0.38;
	CLEARCOAT = .69;
	CLEARCOAT_ROUGHNESS = (OUTPUT_IS_SRGB ? .167 : .143)+.035*(1.0-facing);
	// Career finishes are opt-in. The original four paints render unchanged.
	if (career_finish == 1) {
		METALLIC = max(METALLIC,.67);
		ROUGHNESS *= .83;
	} else if (career_finish == 2) {
		float pearl_edge=pow(1.0-facing,2.1);
		vec3 nacre=vec3(.17,.61,.58);
		ALBEDO=mix(ALBEDO,nacre*mix(.60,.95,facing),pearl_edge*.48);
		CLEARCOAT=max(CLEARCOAT,.78);
		CLEARCOAT_ROUGHNESS*=.85;
	}
	AO = mix(0.52,1.0,dot(texture(ao_texture,uv),ao_channel));
}

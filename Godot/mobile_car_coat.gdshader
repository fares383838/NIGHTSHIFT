shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;
uniform vec4 base_color : source_color;
uniform sampler2D albedo_texture : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D ao_texture : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 ao_channel = vec4(1.0,0.0,0.0,0.0);
uniform vec2 uv_scale = vec2(1.0);
uniform vec2 uv_offset = vec2(0.0);

void fragment() {
	vec2 uv = UV * uv_scale + uv_offset;
	vec3 pigment = base_color.rgb * texture(albedo_texture,uv).rgb;
	ALBEDO = max(vec3(0.002),pigment)*0.72;
	METALLIC = 0.48;
	ROUGHNESS = 0.22;
	SPECULAR = 0.66;
	CLEARCOAT = 0.96;
	CLEARCOAT_ROUGHNESS = 0.12;
	AO = mix(0.52,1.0,dot(texture(ao_texture,uv),ao_channel));
}

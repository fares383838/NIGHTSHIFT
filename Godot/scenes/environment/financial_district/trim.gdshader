shader_type spatial;
uniform float metalness = 0.0;
uniform float rough = 0.68;
uniform float emission = 0.0;
void fragment() {
	ALBEDO = COLOR.rgb;
	METALLIC = metalness;
	ROUGHNESS = rough;
	SPECULAR = .27;
	EMISSION = COLOR.rgb * emission;
}

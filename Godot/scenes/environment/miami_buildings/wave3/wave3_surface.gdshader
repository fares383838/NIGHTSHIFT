shader_type spatial;
varying vec3 tint;
uniform float metalness = 0.0;
uniform float base_roughness = 0.74;
uniform float grit = 0.07;
#if CURRENT_RENDERER == RENDERER_MOBILE
uniform sampler2D finish_grain : repeat_enable, filter_linear_mipmap;
#else
uniform sampler2D finish_grain : repeat_enable, filter_linear_mipmap_anisotropic;
#endif
void vertex() { tint = COLOR.rgb; }
void fragment() {
	vec2 tap = UV * vec2(.37,.39);
	float micro = texture(finish_grain,tap).r - .50;
	float wash = .020*sin(UV.x*.31+cos(UV.y*.19))+.013*sin(UV.y*.71);
	vec3 pigment = OUTPUT_IS_SRGB ? pow(max(tint, vec3(.0001)),vec3(.4545)) : tint;
	ALBEDO = pigment * (1.0+micro*grit+wash);
	METALLIC = metalness;
	ROUGHNESS = clamp(base_roughness + micro*grit,.22,.97);
	SPECULAR = .32;
}

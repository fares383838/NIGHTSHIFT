shader_type spatial;
#include "res://nightshift_scene_lighting.gdshaderinc"
varying vec3 pigment;
uniform float roughness : hint_range(0.0,1.0) = 0.8;
uniform float metalness : hint_range(0.0,1.0) = 0.0;
uniform float emitted = 0.0;
uniform float grain = 0.0;
#if CURRENT_RENDERER == RENDERER_MOBILE
uniform sampler2D finish_grain : repeat_enable, filter_linear_mipmap;
#else
uniform sampler2D finish_grain : repeat_enable, filter_linear_mipmap_anisotropic;
#endif
void vertex() { pigment = COLOR.rgb; }
void fragment() {
    float variation = (texture(finish_grain, UV).r - 0.5) * grain;
    ALBEDO = pigment * (1.0 + variation);
    ROUGHNESS = clamp(roughness + variation, 0.26, 0.98);
    METALLIC = metalness;
    SPECULAR = 0.26;
    EMISSION = emitted * pigment * decorative_lighting();
}

shader_type spatial;
#include "res://nightshift_scene_lighting.gdshaderinc"

// One opaque vertex-colored surface for identical batched fixture geometry.
uniform float energy_srgb = 1.52;
uniform float energy_linear = 2.25;
uniform float albedo_scale = 0.55;
uniform float surface_roughness = 0.50;
uniform float safety_floor : hint_range(0.0, 1.0) = 0.0;
uniform bool pulse = false;
uniform vec4 solid_color : source_color = vec4(1.0);
uniform bool vertex_tint = true;

void fragment() {
    vec3 tint = vertex_tint ? COLOR.rgb : solid_color.rgb;
    float supply = max(decorative_lighting(), safety_floor);
    float power = OUTPUT_IS_SRGB ? energy_srgb : energy_linear;
    if (pulse) {
        power *= 0.26 + 0.74 * smoothstep(0.70, 0.93, sin(TIME * 3.4));
    }
    // A colored frosted diffuser is visible even with no electrical power.
    ALBEDO = tint * albedo_scale;
    EMISSION = tint * power * supply;
    ROUGHNESS = surface_roughness;
    SPECULAR = 0.26;
}

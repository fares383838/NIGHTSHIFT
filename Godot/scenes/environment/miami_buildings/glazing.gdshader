shader_type spatial;
#include "res://nightshift_scene_lighting.gdshaderinc"
varying vec3 local_point;
varying vec3 glazing_tint;
void vertex() {
    local_point = VERTEX;
    glazing_tint = COLOR.rgb;
}
void fragment() {
    vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
    float side = atan(ray.x, ray.z);
    float skyline = 0.045 + 0.035 * sin(29.0 * side) + 0.045 * sin(11.0 * side);
    float sky = smoothstep(skyline - 0.018, skyline + 0.12, ray.y + local_point.y * 0.009);
    float horizon = 1.0 - smoothstep(0.0, 0.24, abs(ray.y - 0.08));
    vec3 reflection = mix(vec3(0.045, 0.13, 0.145), vec3(0.33, 0.48, 0.54), sky);
    reflection += horizon * vec3(0.115, 0.046, 0.036);
    float room = smoothstep(0.04, 0.86, sin(local_point.x * 2.3 + floor(local_point.y / 2.75) * 1.8));
    float warm_room = room * decorative_lighting();
    vec3 interior = mix(glazing_tint * 0.50, glazing_tint * vec3(1.03,0.84,0.72), warm_room);
    ALBEDO = mix(interior, reflection, 0.30);
    // Faint fake reflection is passive. Only occupied-room output fades.
    EMISSION = reflection * 0.062 + warm_room * vec3(0.28, 0.14, 0.057);
    ROUGHNESS = 0.38;
    METALLIC = 0.16;
    SPECULAR = 0.30;
}

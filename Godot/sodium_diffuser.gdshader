shader_type spatial;
#include "res://nightshift_scene_lighting.gdshaderinc"
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 phosphor : source_color = vec4(1.0, 0.68, 0.36, 1.0);
uniform float energy : hint_range(0.0, 16.0) = 7.4;
uniform float safety_floor : hint_range(0.0, 1.0) = 0.0;

varying vec3 fixture;
varying vec3 face_normal;

void vertex() {
	fixture = VERTEX;
	face_normal = NORMAL;
}

void fragment() {
	// The molded lens has frosted ribs, a darker gasket, and a wide central reflector.
	vec2 p = abs(fixture.xz) * 2.0;
	float rim = max(smoothstep(0.80, 0.96, p.x), smoothstep(0.68, 0.94, p.y));
	float bottom = clamp(-face_normal.y, 0.0, 1.0);
	float rib = pow(0.5 + 0.5 * cos(fixture.x * 50.3), 3.0);
	rib *= 1.0 - smoothstep(0.014, 0.088, fwidth(fixture.x));
	float core = exp(-2.9 * p.x * p.x - 5.3 * p.y * p.y);
	float viewing_angle = abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = mix(phosphor.rgb * 0.52, vec3(0.081, 0.066, 0.055), rim);
	ROUGHNESS = mix(0.39, 0.63, rim);
	METALLIC = 0.08 * rim;
	SPECULAR = 0.55;
	EMISSION = phosphor.rgb * energy * (0.48 + core * 0.52 - rib * 0.14)
		* (1.0 - rim * 0.88) * mix(0.16, 1.0, bottom) * mix(0.62, 1.0, viewing_angle)
		* max(safety_floor, decorative_lighting());
}

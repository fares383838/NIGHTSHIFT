shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://nightshift_scene_lighting.gdshaderinc"

// The housing is nonluminous injection-moulded polymer. Tiny opposing glass
// prisms return actual incident lights near their source / the player's view.
varying float lens_region;
varying float amber_prism;
varying float road_origin_distance;
varying float reflector_safety;

void vertex() {
	lens_region = COLOR.r;
	amber_prism = INSTANCE_CUSTOM.x;
	reflector_safety = INSTANCE_CUSTOM.y;
	road_origin_distance = distance(CAMERA_POSITION_WORLD,MODEL_MATRIX[3].xyz);
	if (road_origin_distance>109.0) { VERTEX = vec3(0.0); }
}

void fragment() {
	float optical = step(.5,lens_region);
	vec3 prism = mix(vec3(.58,.68,.73),vec3(.82,.43,.115),step(.5,amber_prism));
	float night = max(decorative_lighting(),reflector_safety);
	float near_face = 1.0-smoothstep(51.,95.,road_origin_distance);
	float face = smoothstep(.14,.79,max(dot(NORMAL,VIEW),0.0));
	float finish = .89+.11*sin(UV.x*96.)*(1.0-smoothstep(.014,.092,fwidth(UV.x)));
	ALBEDO = mix(vec3(.173,.180,.191),prism*(.67+.33*finish),optical);
	METALLIC = 0.0;
	ROUGHNESS = mix(.76,.19,optical);
	SPECULAR = mix(.25,.55,optical);
	// Only the safety-facing prism has an extremely low luminance lift under
	// distant lighting. The actual compact glints come from the light loop.
	EMISSION = prism*optical*near_face*face*night*.075;
}

void light() {
	float incidence = max(dot(NORMAL,LIGHT),0.0);
	DIFFUSE_LIGHT += ALBEDO*LIGHT_COLOR*ATTENUATION*incidence*.31831;
	float near_retro = pow(max(dot(LIGHT,VIEW),0.0),70.0);
	float near_face = 1.0-smoothstep(57.,105.,road_origin_distance);
	float ceiling = LIGHT_IS_DIRECTIONAL ? .09 : .92;
	SPECULAR_LIGHT += ALBEDO*LIGHT_COLOR*ATTENUATION*incidence*near_retro*ceiling*step(.5,lens_region)*near_face;
}

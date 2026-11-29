shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 skin_color : source_color = vec4(0.72, 0.53, 0.45, 1.0);
varying vec3 local_point;
varying vec4 tone;

float grain(vec3 point) {
	return sin(point.x) * sin(point.y) * sin(point.z);
}

void vertex() {
	local_point = VERTEX;
	tone = COLOR;
}

void fragment() {
	// Tone channels describe the dorsal surface, the knuckles and the fingertips.
	float dorsal = tone.r;
	float flush = tone.g;
	float tip = tone.b;
	vec3 p = local_point;
	float mottling = grain(p * 245.0 + vec3(p.z, p.x, p.y) * 115.0);
	float fine = grain(p * 11200.0 + vec3(p.y, p.z, p.x) * 1910.0);
	float footprint = max(length(dFdx(p)), length(dFdy(p)));
	float fine_weight = 1.0 - smoothstep(0.00011, 0.00048, footprint);
	float furrow = tone.a;
	float pore = pow(max(fine, 0.0), 6.0) * fine_weight;
	float mid = grain(p * 1420.0 + vec3(p.y, p.z, p.x) * 320.0);
	vec3 skin = skin_color.rgb * (0.88 + 0.11 * dorsal + 0.044 * mottling + 0.024 * mid - 0.05 * pore);
	skin = mix(skin, skin * vec3(1.13, 0.85, 0.82), flush * 0.52 + tip * 0.32);
	skin = mix(skin, skin * vec3(0.72, 0.56, 0.58), furrow * 0.46);
	float vein = exp(-pow((UV.x - 0.765 - sin(UV.y * 7.0) * 0.042) * 74.0, 2.0));
	vein *= UV.y * (1.0 - UV.y) * 4.0 * dorsal * (1.0 - tip) * UV.y;
	skin = mix(skin, skin * vec3(0.75, 0.99, 1.04), vein * 0.14);
	ALBEDO = skin;
	ROUGHNESS = clamp(0.59 + dorsal * 0.06 - flush * 0.08 + fine * fine_weight * 0.055, 0.45, 0.74);
	SPECULAR = 0.28;
	EMISSION = skin * (0.060 + tip * 0.025);
}

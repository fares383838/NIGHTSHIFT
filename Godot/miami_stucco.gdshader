shader_type spatial;

// Only unpigmented plaster takes the hotel's paint. Ivory trim and brass retain their baked colours.
instance uniform vec4 stucco_tint : source_color = vec4(1.0);
varying vec3 finish_color;
varying float glass;
void vertex() {
	glass = 1.0 - step(.5, COLOR.a);
	float wall = step(0.99, min(COLOR.r, min(COLOR.g, COLOR.b)));
	finish_color = mix(COLOR.rgb, stucco_tint.rgb, wall);
}
void fragment() {
	ALBEDO = finish_color;
	ROUGHNESS = mix(.76,.43,glass);
	SPECULAR = mix(.22,.29,glass);
	METALLIC = .17 * glass;
}

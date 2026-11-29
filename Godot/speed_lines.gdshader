shader_type canvas_item;
render_mode unshaded;

uniform float strength = 0.0;
uniform bool sparse = false;

void fragment() {
	vec2 p = UV - vec2(0.5, 0.41);
	float sector = atan(p.y * 0.62, p.x) * (sparse ? 5.8 : 11.6);
	float band = floor(sector);
	float hash = fract(sin(band * 73.39) * 23487.12);
	float radius = length(p);
	float segment = fract(radius * (8.0 + hash * 3.0) - TIME * (5.0 + hash * 4.0) + hash);
	float width = abs(fract(sector) - (0.28 + 0.38 * hash));
	float line = (1.0 - smoothstep(0.008, 0.025 + fwidth(sector) * 0.42, width))
		* smoothstep(0.08, 0.29, segment) * (1.0 - smoothstep(0.41, 0.70, segment));
	float edge = smoothstep(0.33, 0.49, abs(p.x)) * (1.0 - smoothstep(0.29, 0.50, abs(p.y)));
	COLOR = vec4(0.71, 0.84, 1.0, line * edge * strength * hash);
}

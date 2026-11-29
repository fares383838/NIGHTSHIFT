shader_type spatial;
render_mode cull_disabled;

uniform sampler2D grit : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tile_color : source_color;
uniform vec2 gallery_starts;
uniform vec2 lamp_layout;
uniform int surface_kind = 0; // 0: concrete; 1: tiled wainscot; 2: ceiling.

void fragment() {
	vec2 point = surface_kind == 2 ? UV.yx / 0.32 : UV;
	float station = point.x;
	float local_height = point.y;
	float rail = surface_kind == 2 ? abs(abs(local_height) - 3.12) : abs(local_height - 4.8) * 0.9;
	float origin = mix(gallery_starts.x, gallery_starts.y, step(gallery_starts.y - 1.0, station));
	float pitch = lamp_layout.x;
	float luminaire = abs(mod(station - origin - lamp_layout.y + pitch * 0.5, pitch) - pitch * 0.5);
	float pool = (1.0 - smoothstep(0.35, 6.73, luminaire)) * (1.0 - smoothstep(0.05, 4.5, rail));
	float grain = texture(grit, point * vec2(0.92, 1.2)).r;
	float humidity = texture(grit, point * vec2(0.21, 0.08) + vec2(0.27, 0.44)).r;
	float joints = 1.0 - smoothstep(0.008, 0.035 + min(fwidth(station), 0.10), abs(mod(station + 3.35, 6.7) - 3.35));
	float near = 1.0 - smoothstep(0.08, 0.58, fwidth(station));
	vec3 base = tile_color.rgb * (0.78 + grain * 0.24 + humidity * 0.22 - joints * near * 0.25);
	if (surface_kind == 1) {
		vec2 seams = abs(fract(vec2(station, local_height) * vec2(0.48, 2.77)) - 0.5);
		float grout = max(smoothstep(0.44, 0.50, seams.x), smoothstep(0.46, 0.50, seams.y)) * near;
		float dust = 1.0 - smoothstep(0.27, 1.05, local_height + humidity * 0.18);
		float stripe = smoothstep(1.55, 1.59, local_height) * (1.0 - smoothstep(1.68, 1.72, local_height));
		base *= 1.0 - grout * 0.42 - dust * (0.29 + humidity * 0.13);
		base = mix(base, vec3(0.068, 0.187, 0.188), stripe * 0.88);
		SPECULAR = 0.38;
		ROUGHNESS = 0.66;
	} else {
		SPECULAR = 0.29;
		ROUGHNESS = 0.84;
	}
	vec3 light_tint = vec3(0.61, 0.75, 1.0);
	float first = 1.0 - step(0.5, mod(floor((station - origin - lamp_layout.y) / pitch + 0.5), 6.0));
	light_tint = mix(light_tint, vec3(1.0, 0.66, 0.44), first);
	ALBEDO = base;
	EMISSION = base * (0.028 + 0.21 * pool * light_tint);
}

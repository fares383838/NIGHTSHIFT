shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform bool port_finish = false;
uniform int career_finish = 0;
uniform vec4 base_color : source_color = vec4(0.2, 0.24, 0.30, 1.0);
uniform vec4 pearl_color : source_color = vec4(0.64, 0.74, 0.91, 1.0);
uniform sampler2D albedo_texture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ao_texture : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 ao_channel = vec4(1.0, 0.0, 0.0, 0.0);
uniform vec2 uv_scale = vec2(1.0);
uniform vec2 uv_offset = vec2(0.0);

varying vec3 paint_position;

void vertex() {
	// Imported vehicle meshes use different units. Keep the clear coat's relief in meters.
	paint_position = VERTEX * vec3(length(MODEL_MATRIX[0].xyz),
			length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
}

float hash_cell(vec3 cell) {
	cell = fract(cell * vec3(0.1031, 0.0973, 0.1099));
	cell += dot(cell, cell.yzx + 33.33);
	return fract((cell.x + cell.y) * cell.z);
}

float noise3(vec3 p) {
	vec3 origin = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float x00 = mix(hash_cell(origin), hash_cell(origin + vec3(1.0, 0.0, 0.0)), f.x);
	float x10 = mix(hash_cell(origin + vec3(0.0, 1.0, 0.0)), hash_cell(origin + vec3(1.0, 1.0, 0.0)), f.x);
	float x01 = mix(hash_cell(origin + vec3(0.0, 0.0, 1.0)), hash_cell(origin + vec3(1.0, 0.0, 1.0)), f.x);
	float x11 = mix(hash_cell(origin + vec3(0.0, 1.0, 1.0)), hash_cell(origin + vec3(1.0, 1.0, 1.0)), f.x);
	return mix(mix(x00, x10, f.y), mix(x01, x11, f.y), f.z);
}

void fragment() {
	vec2 uv = UV * uv_scale + uv_offset;
	vec3 pigment = max(base_color.rgb * texture(albedo_texture, uv).rgb, vec3(0.0030));
	vec3 geom_normal = normalize(NORMAL);
	float facing = clamp(dot(geom_normal, normalize(VIEW)), 0.0, 1.0);
	float grazing = pow(1.0 - facing, 2.5);

	// The body color stays dominant under the pearl layer, even at glancing angles.
	float brightness = dot(pigment, vec3(0.2126, 0.7152, 0.0722));
	vec3 pearl = mix(pigment, pearl_color.rgb * max(brightness, 0.025), 0.27);

	vec3 flakes = paint_position * 680.0;
	float flake_footprint = max(length(dFdx(flakes)), length(dFdy(flakes)));
	float resolvable_flakes = 1.0 - smoothstep(0.45, 1.4, flake_footprint);
	float flake = 0.0;
	if (resolvable_flakes > 0.002) {
		flake = smoothstep(0.76, 0.99, noise3(flakes)) * resolvable_flakes;
	}

	// Very shallow orange peel shapes the broad coat reflections across curved panels.
	vec3 peel_coordinates = paint_position * 145.0;
	float peel_footprint = max(length(dFdx(peel_coordinates)), length(dFdy(peel_coordinates)));
	float peel_detail = 1.0 - smoothstep(0.55, 1.5, peel_footprint);
	float peel = 0.5;
	if (peel_detail > 0.002) { peel = noise3(peel_coordinates); }
	float height = (peel * 0.000043 + flake * 0.000007) * peel_detail;
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 cross_x = cross(dpdy, geom_normal);
	vec3 cross_y = cross(geom_normal, dpdx);
	float area = dot(dpdx, cross_x);
	vec3 relief = (dFdx(height) * cross_x + dFdy(height) * cross_y) * sign(area);
	if (abs(area) > 1e-12) {
		NORMAL = normalize(abs(area) * geom_normal - relief);
	}

	ALBEDO = mix(pigment, pearl, grazing) + flake * pearl_color.rgb * 0.018;
	METALLIC = clamp((port_finish ? 0.30 + flake * 0.24 : 0.23 + flake * 0.28), 0.0, 1.0);
	ROUGHNESS = (port_finish ? 0.30 : 0.33) + (peel - 0.5) * 0.037 * peel_detail - flake * 0.055;
	SPECULAR = 0.35 + flake * 0.11;
	// A broad, clear edge lobe sits above the coloured metallic finish.
	// Use only scene lights/sky, never a hard-coded glowing reflection stripe.
	CLEARCOAT = 0.69 - flake * 0.035;
	CLEARCOAT_ROUGHNESS = (port_finish ? 0.143 : 0.167)
		+ 0.035 * (1.0 - facing) + (peel - 0.5) * 0.021 * peel_detail;
	// Career finishes are opt-in. The original four paints render unchanged.
	if (career_finish == 1) {
		METALLIC = max(METALLIC,.67);
		ROUGHNESS *= .83;
	} else if (career_finish == 2) {
		float pearl_edge=pow(1.0-facing,2.1);
		vec3 nacre=vec3(.17,.61,.58);
		ALBEDO=mix(ALBEDO,nacre*mix(.60,.95,facing),pearl_edge*.48);
		CLEARCOAT=max(CLEARCOAT,.78);
		CLEARCOAT_ROUGHNESS*=.85;
	}
	AO = mix(0.45, 1.0, dot(texture(ao_texture, uv), ao_channel));
}

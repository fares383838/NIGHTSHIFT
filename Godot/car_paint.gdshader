shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Hero finish. Both lobes receive the real scene lighting and reflection radiance.
uniform vec4 base_color : source_color = vec4(.20, .24, .30, 1.);
uniform vec4 pearl_color : source_color = vec4(.72, .79, .84, 1.);
uniform sampler2D albedo_texture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ao_texture : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_ao = false;
uniform bool ao_on_uv2 = false;
uniform bool has_normal_map = false;
uniform float painted_normal_depth = .22;
uniform vec4 ao_channel = vec4(1.,0.,0.,0.);
uniform vec2 uv_scale = vec2(1.);
uniform vec2 uv_offset = vec2(0.);
uniform vec2 ao_uv_scale = vec2(1.);
uniform vec2 ao_uv_offset = vec2(0.);
uniform int career_finish = 0;
uniform int finish_quality = 1;
uniform float alloy_content = .30;

varying vec3 panel_meters;

void vertex() {
	// Stable on each moving body panel; imported vehicles do not share units.
	panel_meters = VERTEX * vec3(length(MODEL_MATRIX[0].xyz),
		length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
}

float fractional_seed(vec3 cell) {
	cell = fract(cell * vec3(.1031,.0973,.1099));
	cell += dot(cell, cell.yzx + 33.33);
	return fract((cell.x + cell.y) * cell.z);
}

float lacquer_relief(vec3 p) {
	// Periodic decorrelation, not view-aligned texture, so folds don't swim.
	return .51 * sin(dot(p, vec3(1.0,1.3,-1.7)))
		 + .30 * sin(dot(p, vec3(-2.2,1.8,1.1)))
		 + .19 * sin(dot(p, vec3(2.4,-2.8,2.1)));
}

void fragment() {
	vec2 uv = UV * uv_scale + uv_offset;
	vec3 pigment = max(base_color.rgb * texture(albedo_texture, uv).rgb, vec3(.0023));
	vec3 geom = normalize(NORMAL);
	float facing = clamp(dot(geom, normalize(VIEW)), 0., 1.);
	float grazing = 1. - facing;
	float shoulder = grazing * grazing * grazing;
	float polished_metal = float(career_finish == 1);
	float tri_coat = float(career_finish == 2);
	float flake = 0.;
	float peel = 0.;
	
	if (finish_quality >= 1) {
		// Subpixel flakes go away before the car moves fast or recedes; the
		// continuous base and clearcoat lobes remain. No temporal jitter.
		vec3 p = panel_meters * vec3(381.,407.,393.); // approx 2.5 mm cells
		float pixel = max(length(dFdx(p)), length(dFdy(p)));
		float plasticity = 1. - smoothstep(.40,1.04,pixel);
		if (plasticity > .003) {
			vec3 cell = floor(p);
			float seed = fractional_seed(cell);
			vec3 fleck = fract(p) - vec3(.35,.52,.58) - (seed-.5)*.24;
			float center = max(max(abs(fleck.x), abs(fleck.y)), abs(fleck.z));
			flake = smoothstep(.72,.97,seed) *
				(1.-smoothstep(.15,.16+pixel*.41,center)) * plasticity;
		}
	}
	
	if (finish_quality >= 2 && !OUTPUT_IS_SRGB && !has_normal_map) {
		vec3 p = panel_meters * 117.;
		float footprint = max(length(dFdx(p)),length(dFdy(p)));
		float visible_relief = 1. - smoothstep(.20,.75,footprint);
		peel = lacquer_relief(p) * visible_relief;
		float thickness = peel * .000023;
		vec3 dpdx = dFdx(VERTEX);
		vec3 dpdy = dFdy(VERTEX);
		vec3 tx = cross(dpdy,geom);
		vec3 ty = cross(geom,dpdx);
		float area = dot(dpdx,tx);
		vec3 relief = sign(area) * (dFdx(thickness)*tx + dFdy(thickness)*ty);
		if (abs(area) > 1e-12) {
			NORMAL = normalize(abs(area)*geom - relief);
		}
	}
	if (has_normal_map) {
		NORMAL_MAP = texture(normal_texture,uv).rgb;
		NORMAL_MAP_DEPTH = painted_normal_depth;
	}
	
	float value = dot(pigment, vec3(.2126,.7152,.0722));
	vec3 pearlescence = pearl_color.rgb * value * .18 + pigment * .82;
	ALBEDO = mix(pigment,pearlescence, shoulder*.26)
			+ pearl_color.rgb * (flake * (.004 + value*.018));
	// Keep the unlockable chrome distinct from the mint/turquoise pearl.
	vec3 nacre = OUTPUT_IS_SRGB ? vec3(.51,.81,.79) : vec3(.17,.61,.58);
	ALBEDO = mix(ALBEDO,nacre*(.62 + .25*facing),shoulder*tri_coat*.58);
	METALLIC = clamp(alloy_content + flake*.33 + polished_metal*.38 + tri_coat*.055, .10,.79);
	// The narrower colorless surface lobe is separate from the broader
	// pigmented layer. GL has no second IBL lobe, so narrow its first slightly.
	ROUGHNESS = clamp((OUTPUT_IS_SRGB ? .267 : .314) - flake*.047
			- polished_metal*.084 - tri_coat*.021 + peel*.022, .185,.58);
	SPECULAR = .46 + .035*flake;
	CLEARCOAT = .84 + polished_metal*.055 + tri_coat*.065;
	CLEARCOAT_ROUGHNESS = .101 + shoulder*.046 - polished_metal*.027
				- tri_coat*.012 + peel*.018;
	if (has_ao) {
		vec2 ao_uv = ao_on_uv2 ? UV2 * ao_uv_scale + ao_uv_offset : uv;
		AO = mix(.47,1.,dot(texture(ao_texture,ao_uv),ao_channel));
	}
}

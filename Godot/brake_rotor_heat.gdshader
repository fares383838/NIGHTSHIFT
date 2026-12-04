shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform mat4 rotor_frame;
uniform float rotor_radius = 0.17;
uniform float temperature_c : hint_range(40.0,1000.0) = 65.0;
uniform bool drilled = true;
uniform bool carbon = false;
uniform vec4 steel : source_color = vec4(.32,.33,.34,1.);
uniform sampler2D metal_reference : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform bool use_reference = false;
varying vec2 disc;
varying float axial;

void vertex() {
	disc = (rotor_frame * vec4(VERTEX, 1.)).yz / max(rotor_radius, .01);
	axial = abs(normalize(mat3(rotor_frame)*NORMAL).x);
}

void fragment() {
	float r = length(disc);
	float aa = max(fwidth(r),.001);
	float sweep = smoothstep(.49-aa,.63+aa,r)*(1.-smoothstep(.955-aa, .995+aa,r));
	float ring = sweep * mix(.26,1.,smoothstep(.16,.76,axial));
	// Drilled darker slots ride the rotor rather than the stationary caliper.
	float angle = atan(disc.y,disc.x);
	float tooth = fract(angle * 2.22817 + r * 2.71);
	float holes = 0.;
	if (drilled && aa < .055) {
		float arc = (tooth - .5)*.177*r;
		float radial = abs(fract((r-.625)*9.85+.18)-.5) / 9.85;
		float dot_r = length(vec2(arc,radial));
		holes = (1.-smoothstep(.012,.012+aa,dot_r))*ring*(1.-smoothstep(.018,.055,aa));
	}
	float groove = (0.50 + .50*sin(r*238.0))*(1.-smoothstep(.010,.043,aa));
	vec3 cold = steel.rgb * (.86 + ring*.24 + groove*.075);
	if (use_reference) {
		cold = mix(cold,texture(metal_reference,UV).rgb*steel.rgb*1.52,.62);
	}
	float oxide = smoothstep(285.,690.,temperature_c)*ring;
	float radiance = pow(smoothstep(465.,940.,temperature_c),1.37);
	vec3 blackbody = mix(vec3(1.,.045,.007),vec3(1.,.36,.063),smoothstep(545.,940.,temperature_c));
	float renderer_power = OUTPUT_IS_SRGB ? 1.37 : 2.48;
	ALBEDO = cold * (1.-holes*.66) * mix(vec3(1.),vec3(.69,.49,.43),.48*oxide);
	METALLIC = carbon ? .21 : .76;
	ROUGHNESS = clamp((carbon ? .68 : .43)-ring*.11+holes*.26+oxide*.15,.26,.88);
	SPECULAR = carbon ? .28 : .41;
	EMISSION = blackbody * renderer_power * radiance * ring * (1.-holes*.91) * (carbon ? .66 : 1.0);
}

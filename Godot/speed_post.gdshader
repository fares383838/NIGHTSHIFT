shader_type canvas_item;
render_mode unshaded;

uniform sampler2D frame_copy : hint_screen_texture, filter_linear, repeat_disable;
uniform float amount = 0.0;
uniform bool cockpit = false;
uniform bool mobile = false;
uniform bool cinematic = false;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 from_horizon = uv - vec2(.5, cockpit ? .45 : .40);
	float edge=smoothstep(cockpit ? .31 : (cinematic ? .265 : .236),.50,abs(from_horizon.x));
	// Keep the vanishing point, car, instruments and all UI completely sharp.
	if (cockpit) { edge*=1.-smoothstep(.48,.66,uv.y); }
	if (edge<.003 || amount<(cinematic ? .003 : .012)) { discard; }
	vec3 color=texture(frame_copy,uv).rgb;
	vec2 direction=from_horizon*edge*amount*(mobile ? .056 : (cinematic ? .124 : .081));
	vec3 first=texture(frame_copy,uv-direction*.30).rgb;
	vec3 last=texture(frame_copy,uv-direction*.85).rgb;
	vec3 blur=color*.39+first*.37+last*.24;
	if (!mobile) {
		vec3 mid=texture(frame_copy,uv-direction*.53).rgb;
		vec3 tip=texture(frame_copy,uv-direction*.99).rgb;
		blur=blur*.76+mid*.17+tip*.07;
	}
	float response=edge*smoothstep(.03,.94,amount);
	if (cinematic) {
		// Optical compression is limited to the edge; no central smear or
		// extra screen fetches. Tiny wavelength dispersion on the moving tail.
		blur += (first-last)*vec3(.09,0.0,-.076)*amount;
		response = edge*smoothstep(.012,.74,amount)*.86;
	}
	vec3 result=mix(color,blur,response);
	if (cinematic) {
		float corners = edge*edge*mix(.44,1.0,smoothstep(.10,.52,abs(from_horizon.y)));
		result *= 1.0-.14*corners*amount;
	}
	COLOR=vec4(max(result,vec3(0.0)),1.0);
}

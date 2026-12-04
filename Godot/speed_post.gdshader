shader_type canvas_item;
render_mode unshaded;

uniform sampler2D frame_copy : hint_screen_texture, filter_linear, repeat_disable;
uniform float amount = 0.0;
uniform bool cockpit = false;
uniform bool mobile = false;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 from_horizon = uv - vec2(.5, cockpit ? .45 : .40);
	float edge=smoothstep(cockpit ? .31 : .236,.50,abs(from_horizon.x));
	// Keep the vanishing point, car, instruments and all UI completely sharp.
	if (cockpit) { edge*=1.-smoothstep(.48,.66,uv.y); }
	if (edge<.003 || amount<.012) { discard; }
	vec3 color=texture(frame_copy,uv).rgb;
	vec2 direction=from_horizon*edge*amount*(mobile ? .056 : .081);
	vec3 first=texture(frame_copy,uv-direction*.30).rgb;
	vec3 last=texture(frame_copy,uv-direction*.85).rgb;
	vec3 blur=color*.39+first*.37+last*.24;
	if (!mobile) {
		vec3 mid=texture(frame_copy,uv-direction*.53).rgb;
		vec3 tip=texture(frame_copy,uv-direction*.99).rgb;
		blur=blur*.76+mid*.17+tip*.07;
	}
	float response=edge*smoothstep(.03,.94,amount);
	COLOR=vec4(mix(color,blur,response),1.0);
}

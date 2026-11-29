shader_type spatial;
render_mode cull_disabled,diffuse_lambert_wrap;
void fragment(){
	float t=UV.y;
	float across=abs(UV.x*2.-1.);
	float width=pow(max(sin(t*3.14159),0.),.68);
	ALPHA=width-across+.5;
	ALPHA_SCISSOR_THRESHOLD=.5;
	float rib=1.-smoothstep(.018,.074,across);
	vec3 green=mix(vec3(.026,.093,.046),vec3(.14,.34,.105),t);
	ALBEDO=green*COLOR.rgb*(.82+.18*cos(t*49.+across*12.))+rib*vec3(.07,.11,.027);
	ROUGHNESS=.64; BACKLIGHT=vec3(.075,.12,.038);
}

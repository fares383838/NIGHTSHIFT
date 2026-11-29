shader_type sky;
uniform sampler2D haze : repeat_enable, filter_linear_mipmap;
void sky() {
	float h = clamp(EYEDIR.y,0.0,1.0);
	float cloud = texture(haze,vec2(SKY_COORDS.x*2.0,SKY_COORDS.y)).r;
	float bank = (1.0-smoothstep(0.0,0.38,h));
	vec3 sky = mix(vec3(0.081,0.093,0.135),vec3(0.012,0.021,0.044),smoothstep(0.0,0.48,h));
	float port = max(dot(EYEDIR,normalize(vec3(-0.4,0.02,-0.9))),0.0);
	// Static radiance card: workshop strips and sodium lamps seen by curved clear coat.
	// Only baked into the reflection cubemap, once when the sky changes.
	if (AT_CUBEMAP_PASS) {
		float az = SKY_COORDS.x*24.0;
		float seed = fract(floor(az)*0.61803);
		float panel = (1.0-smoothstep(0.12,0.43,abs(fract(az)-0.5))) *
			(1.0-smoothstep(0.012,0.042,abs(EYEDIR.y-(0.12+0.17*seed))));
		sky += mix(vec3(1.0,0.45,0.14),vec3(0.73,0.85,1.0),step(0.55,seed))*panel*4.0;
	}
	COLOR = sky*(0.70+0.43*cloud) + vec3(0.102,0.047,0.020)*bank*port*port;
}

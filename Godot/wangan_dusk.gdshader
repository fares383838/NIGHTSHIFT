shader_type sky;

uniform sampler2D panorama : source_color, filter_linear, repeat_enable;
uniform vec3 sun_direction = vec3(-0.19, 0.15, -0.97);
uniform float panorama_turn = 0.34;

void sky() {
	vec2 panorama_uv = vec2(fract(SKY_COORDS.x + panorama_turn), SKY_COORDS.y);
	vec3 clouds = texture(panorama, panorama_uv).rgb;
	clouds *= vec3(1.09, 0.97, 0.90) / (vec3(1.0) + clouds * 0.78);
	clouds = pow(max(clouds, vec3(0.0)), vec3(1.18));
	float elevation = max(EYEDIR.y, 0.0);
	vec3 direction = normalize(sun_direction);
	float facing = max(dot(EYEDIR, direction), 0.0);
	float haze = 1.0 - smoothstep(0.0, 0.32, elevation);
	vec3 horizon = mix(vec3(0.18, 0.28, 0.42), vec3(0.87, 0.40, 0.15), pow(facing, 5.0));
	vec3 color = mix(clouds, horizon, haze * 0.41);
	float halo = pow(facing, 65.0) * 0.19 + pow(facing, 420.0) * 0.39;
	float disc = smoothstep(0.99990, 0.99996, facing);
	color += vec3(1.0, 0.47, 0.16) * halo;
	// Keep the painted solar disc out of the radiance cubemap to avoid a second specular sun.
	COLOR = color + vec3(1.0, 0.76, 0.43) * disc * (AT_CUBEMAP_PASS ? 0.0 : 4.6);
}

shader_type spatial;
render_mode cull_disabled;

uniform sampler2D aggregate : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 paint : source_color = vec4(1.0);
uniform bool ribbon = false;
varying vec2 ground;
varying float bead_return;

float aggregate_mask(float value, bool samples_are_srgb) {
	float encoded = samples_are_srgb ? value : sqrt(max(value, 0.0)) + 0.013;
	return clamp((encoded - 0.066) * 7.0, 0.0, 1.0);
}

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec3 stone = texture(aggregate, ground * 1.72).rgb;
	float mineral = aggregate_mask(dot(stone, vec3(0.30, 0.55, 0.15)), OUTPUT_IS_SRGB);
	float streak = aggregate_mask(texture(aggregate, ground * vec2(0.43, 0.24) + vec2(0.27, 0.41)).r, OUTPUT_IS_SRGB);
	float beads = aggregate_mask(texture(aggregate, ground * 6.20 + vec2(0.67, 0.24)).r, OUTPUT_IS_SRGB);
	float weather = aggregate_mask(texture(aggregate, ground * 0.18 + vec2(0.41, 0.83)).r, OUTPUT_IS_SRGB);
	float dirt = aggregate_mask(texture(aggregate, ground * vec2(0.71, 0.57) + vec2(0.76, 0.28)).r, OUTPUT_IS_SRGB);
	float footprint = length(fwidth(ground));
	float resolvable = 1.0 - smoothstep(0.033, 0.38, footprint);
	float worn = (1.0 - smoothstep(0.22, 0.42, mineral)) * smoothstep(0.23, 0.65, streak);
	if (ribbon) {
		float lateral = UV.x / 0.32;
		float road_x = abs(lateral - step(6.7, lateral) * 13.4);
		float from_center = min(abs(road_x - 1.75), abs(road_x - 5.25));
		float damaged_edge = (dirt - 0.5) * 0.016 * resolvable;
		float rim = smoothstep(0.035, 0.075, from_center + damaged_edge);
		worn = max(worn, rim * smoothstep(0.31, 0.65, streak + mineral * 0.22));
	}
	float bead_detail = 1.0 - smoothstep(0.012, 0.12, footprint);
	float chips = clamp(worn * (0.39 + resolvable * 0.72) * (0.48 + weather * 0.73), 0.0, 0.92);
	float granules = (beads - 0.5) * bead_detail;
	float traffic_polish = smoothstep(0.27, 0.67, streak) * (1.0 - chips);
	float road_film = smoothstep(0.44, 0.72, dirt) * smoothstep(0.26, 0.66, weather);
	vec3 pigment = paint.rgb * (mix(0.70, 1.02, streak) + granules * 0.18)
		* mix(vec3(1.0), vec3(0.78, 0.73, 0.65), road_film * 0.42);
	ALBEDO = mix(pigment, stone * vec3(1.27, 1.32, 1.38), chips * 0.90);
	AO = mix(1.0, 0.78, chips);
	float unresolved_highlights = smoothstep(0.13, 0.80, footprint);
	ROUGHNESS = mix(0.59 - traffic_polish * 0.22 - granules * 0.10 + unresolved_highlights * 0.10, 0.88, chips);
	SPECULAR = mix(0.47 + granules * 0.13, 0.30, chips);
	bead_return = (1.0 - chips) * (1.0 - road_film * 0.32) * mix(0.51, smoothstep(0.16, 0.77, beads), bead_detail);
	float relief = 0.0008 * granules - 0.0010 * chips * resolvable;
	vec3 position_x = dFdx(VERTEX);
	vec3 position_y = dFdy(VERTEX);
	vec3 gradient_x = cross(position_y, NORMAL);
	vec3 gradient_y = cross(NORMAL, position_x);
	float determinant = dot(position_x, gradient_x);
	if (abs(determinant) > 1e-12) {
		NORMAL = normalize(abs(determinant) * NORMAL -
			sign(determinant) * (gradient_x * dFdx(relief) + gradient_y * dFdy(relief)));
	}
}

void light() {
	if (LIGHT_IS_AREA) {
		DIFFUSE_LIGHT += LIGHT_AREA_DIFFUSE_MULTIPLIER * ATTENUATION * LIGHT_COLOR;
		SPECULAR_LIGHT += LIGHT_AREA_SPECULAR_MULTIPLIER * ATTENUATION * LIGHT_COLOR * SPECULAR_AMOUNT;
	} else {
		vec3 light_color = LIGHT_COLOR * ATTENUATION / PI;
		float incidence = max(dot(NORMAL, LIGHT), 0.0);
		vec3 halfway = normalize(LIGHT + VIEW + NORMAL * 0.00001);
		float facing = max(dot(NORMAL, VIEW), 0.0001);
		float halfway_facing = max(dot(NORMAL, halfway), 0.0);
		float alpha_squared = pow(max(ROUGHNESS, 0.13), 4.0);
		float distribution = halfway_facing * halfway_facing * (alpha_squared - 1.0) + 1.0;
		distribution = alpha_squared / max(distribution * distribution, 0.0001);
		float geometry = 0.5 / max(facing * sqrt(incidence * incidence * (1.0 - alpha_squared) + alpha_squared) +
			incidence * sqrt(facing * facing * (1.0 - alpha_squared) + alpha_squared), 0.0001);
		float fresnel = mix(0.039, 1.0, pow(1.0 - clamp(dot(VIEW, halfway), 0.0, 1.0), 5.0));
		DIFFUSE_LIGHT += light_color * incidence * 0.96;
		SPECULAR_LIGHT += light_color * incidence * distribution * geometry * fresnel * SPECULAR_AMOUNT;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
		// GLES3 can omit this built-in from its directional-only shader variant.
		if (!LIGHT_IS_DIRECTIONAL) {
			// Glass beads return part of a headlamp's light toward its source.
			// Only the source-facing lobe brightens and it retains distance and shadow falloff.
			float alignment = smoothstep(0.978, 0.9991, dot(LIGHT, VIEW));
			DIFFUSE_LIGHT += light_color * bead_return * alignment * sqrt(incidence) * 0.43;
		}
#endif
	}
}

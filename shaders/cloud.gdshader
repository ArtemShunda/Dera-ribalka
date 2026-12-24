shader_type spatial;
render_mode ambient_light_disabled, fog_disabled, shadows_disabled;

// Low-poly cloud: flat facets shaded from a cool underside to a warm sunlit side.

uniform vec3 light_color : source_color = vec3(1.0, 0.86, 0.7);
uniform vec3 body_color : source_color = vec3(0.8, 0.64, 0.58);
uniform vec3 base_color : source_color = vec3(0.56, 0.48, 0.52);
uniform vec3 haze_color : source_color = vec3(0.9, 0.68, 0.49);
uniform float haze_distance = 900.0;

varying vec3 world_normal;

void vertex() {
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float haze = 1.0 - exp(-length(VERTEX) / haze_distance);
	vec3 shade = mix(base_color, body_color, smoothstep(-0.5, 0.6, world_normal.y));
	EMISSION = mix(shade, haze_color, haze);
	// What the sun adds on top, fading out with distance.
	ALBEDO = max(light_color - shade, vec3(0.0)) * (1.0 - haze);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float facing = smoothstep(-0.25, 0.8, dot(NORMAL, LIGHT));
		// Thin edges glow when the sun is behind the cloud.
		float rim = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0) * max(dot(-VIEW, LIGHT), 0.0);
		// The flat underside stays in shade.
		rim *= smoothstep(-0.2, 0.5, world_normal.y);
		DIFFUSE_LIGHT += vec3(max(facing, rim));
	}
}

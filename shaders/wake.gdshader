shader_type spatial;
render_mode cull_disabled, depth_draw_never, ambient_light_disabled, specular_disabled;

// Foam trail built by wake.gd. UV.x runs from -1 to 1 across the trail, UV.y is metres
// travelled, COLOR.r is age from 0 to 1 and COLOR.a is strength.

uniform sampler2D foam_noise : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 foam_color : source_color = vec3(0.86, 0.9, 0.83);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float across = abs(UV.x);
	float age = COLOR.r;
	float noise = texture(foam_noise, world_pos.xz * 0.16).r * 0.6 + texture(foam_noise, world_pos.xz * 0.41).r * 0.4;

	// Two spreading arms, plus churned water from the motor that dies out sooner.
	float arms = smoothstep(0.55, 0.85, across) * (1.0 - smoothstep(0.88, 1.0, across));
	float churn = (1.0 - smoothstep(0.1, 0.6, across)) * (1.0 - smoothstep(0.0, 0.55, age));
	float shape = max(arms * 0.9, churn);

	// Foam breaks into smaller patches as it ages.
	float threshold = mix(0.28, 0.6, age);
	float foam = smoothstep(threshold, threshold + 0.08, noise * mix(0.6, 1.15, shape));

	ALBEDO = foam_color;
	EMISSION = foam_color * 0.75;
	ALPHA = foam * smoothstep(0.15, 0.3, shape) * (1.0 - smoothstep(0.5, 1.0, age)) * COLOR.a * 0.95;
}

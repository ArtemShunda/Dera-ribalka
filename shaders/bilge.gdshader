shader_type spatial;
render_mode specular_disabled, depth_draw_never, shadows_disabled;

// Water in the bottom of an open boat: murky, but the planks show through where it is shallow. It lies level while
// the boat rocks under it. See hull_trouble.gd.

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 shallow_color : source_color = vec3(0.15, 0.35, 0.34);
uniform vec3 deep_color : source_color = vec3(0.07, 0.235, 0.25);
uniform vec3 sheen_color : source_color = vec3(0.42, 0.55, 0.52);
// How much the surface rises for every metre to starboard and astern.
uniform vec2 slope = vec2(0.0);
// How lively it moves, from 0 to 1.
uniform float stir = 0.0;

varying vec2 spot;

float chance(vec2 cell) {
	vec3 mixed = fract(vec3(cell.xyx) * 0.1031);
	mixed += dot(mixed, mixed.yzx + 33.33);
	return fract((mixed.x + mixed.y) * mixed.z);
}

float soft_noise(vec2 at) {
	vec2 cell = floor(at);
	vec2 part = smoothstep(0.0, 1.0, fract(at));
	return mix(mix(chance(cell), chance(cell + vec2(1.0, 0.0)), part.x),
			mix(chance(cell + vec2(0.0, 1.0)), chance(cell + vec2(1.0, 1.0)), part.x), part.y);
}

void vertex() {
	spot = VERTEX.xz;
	VERTEX.y += dot(spot, slope);
	VERTEX.y += sin(spot.x * 7.0 + TIME * 2.1) * sin(spot.y * 4.6 - TIME * 1.7) * mix(0.002, 0.009, stir);
}

void fragment() {
	// How much water one looks through, straight down.
	float raw = texture(depth_texture, SCREEN_UV).r;
	vec4 ground = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float through = max(length(ground.xyz / ground.w) - length(VERTEX), 0.0);
	float deep = through * max(dot(VIEW, normalize(mat3(VIEW_MATRIX) * vec3(0.0, 1.0, 0.0))), 0.12);

	// A few soft, torn patches of sky, that drift and stretch as the water moves.
	vec2 drift = vec2(TIME * 0.05, -TIME * 0.035) + slope * 2.0;
	vec2 bent = spot + (vec2(soft_noise(spot * 5.0 + drift * 3.0), soft_noise(spot * 5.0 - drift * 3.0 + 7.0)) - 0.5) * 0.22;
	float pattern = soft_noise(bent * vec2(3.2, 6.5) + drift * 4.0) * 0.7 + soft_noise(bent * vec2(8.0, 15.0) - drift * 5.0) * 0.3;
	float soft = max(fwidth(pattern), 0.015);
	float sheen = smoothstep(0.66 - soft, 0.66 + soft, pattern);

	float murk = 1.0 - exp(-deep * 13.0);
	ALBEDO = mix(mix(shallow_color, deep_color, murk), sheen_color, sheen * 0.4);
	// Thins out to nothing at the edge, instead of ending in a line.
	ALPHA = mix(0.5, 0.9, max(murk, sheen * 0.35)) * smoothstep(0.0, 0.012, deep);
	ROUGHNESS = 1.0;
}

shader_type spatial;
render_mode specular_disabled, depth_draw_opaque, cull_disabled;

// Running water in flat colours: a few drifting dashes, and white streaks where it falls.
// UV is in metres, across and along the stream. COLOR.r is 1 where the water falls.

uniform vec3 water_color : source_color = vec3(0.1, 0.33, 0.34);
uniform vec3 foam_color : source_color = vec3(0.86, 0.9, 0.86);
// Metres a second.
uniform float speed = 1.1;
// How large the pattern is.
uniform float size = 1.0;

float chance(vec2 cell) {
	// Without huge factors: the same cell must give the same number from every side, or the pattern breaks.
	vec3 mixed = fract(vec3(cell.xyx) * 0.1031);
	mixed += dot(mixed, mixed.yzx + 33.33);
	return fract((mixed.x + mixed.y) * mixed.z);
}

float soft_noise(vec2 spot) {
	vec2 cell = floor(spot);
	vec2 part = smoothstep(0.0, 1.0, fract(spot));
	return mix(mix(chance(cell), chance(cell + vec2(1.0, 0.0)), part.x),
			mix(chance(cell + vec2(0.0, 1.0)), chance(cell + vec2(1.0, 1.0)), part.x), part.y);
}

void fragment() {
	float fall = COLOR.r;
	vec2 spot = UV / size;
	float streaks = soft_noise(vec2(spot.x * 4.0, spot.y * 0.9 - TIME * speed));
	float soft = max(fwidth(streaks), 0.03);
	float border = mix(0.84, 0.56, fall);
	float foam = smoothstep(border - soft, border + soft, streaks) * mix(0.35, 0.9, fall);
	ALBEDO = mix(water_color * mix(1.0, 1.5, fall), foam_color, foam);
	ALPHA = mix(0.66, 0.92, max(foam, fall));
	ROUGHNESS = 1.0;
}

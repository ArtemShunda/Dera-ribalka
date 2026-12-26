shader_type spatial;
render_mode cull_disabled, depth_draw_never, ambient_light_disabled, specular_disabled;

// Foam trail built by wake.gd. UV.x runs from -1 to 1 across the trail, UV.y is metres
// travelled, COLOR.r is age from 0 to 1 and COLOR.a is strength.

uniform sampler2D foam_noise : repeat_enable, filter_linear_mipmap_anisotropic;
// Cell pattern whose dark edges become the lacy foam lines, as in the sea shader.
uniform sampler2D foam_cells : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 foam_color : source_color = vec3(0.86, 0.9, 0.83);
// Metres from one pair of curls to the next.
uniform float curl_spacing = 0.8;
// How the trail widens. wake.gd sets these.
uniform float trail_start = 0.7;
uniform float trail_spread = 1.5;
uniform float trail_lifetime = 6.0;
uniform float opacity : hint_range(0.0, 1.0) = 0.85;

// The brightness and colour of the day; white is the golden hour.
uniform vec3 daylight = vec3(1.0);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float chance(vec2 cell) {
	vec3 mixed = fract(vec3(cell.xyx) * 0.1031);
	mixed += dot(mixed, mixed.yzx + 33.33);
	return fract((mixed.x + mixed.y) * mixed.z);
}

void fragment() {
	float age = COLOR.r;
	float ragged = texture(foam_noise, world_pos.xz * 0.12).r - 0.5;
	// The same in metres: across the trail, whose edges are "half_width" away, and along it.
	float half_width = trail_start + trail_spread * pow(age * trail_lifetime, 0.75);
	vec2 spot = vec2(UV.x * half_width, UV.y) + ragged * 0.22 + (texture(foam_noise, world_pos.xz * 0.5).r - 0.5) * 0.09;

	// Loose curls, each a piece of a ring that is thickest in the middle, on both sides of the trail.
	float curls = 0.0;
	float row = floor(UV.y / curl_spacing);
	for (int i = -1; i <= 1; i++) {
		for (int j = 0; j < 2; j++) {
			float side = float(j) * 2.0 - 1.0;
			vec2 cell = vec2(mod(row + float(i), 512.0), float(j) * 17.0);
			float size = chance(cell + 3.1);
			float turn = chance(cell + 7.7);
			vec2 middle = vec2(side * mix(0.12, 0.62, chance(cell)) * half_width, (row + float(i) + 0.2 + 0.6 * turn) * curl_spacing);
			vec2 off = spot - middle;
			float radius = mix(0.2, 0.55, size) * mix(0.75, 1.3, smoothstep(0.0, 0.3, age));
			// They bulge backwards and outwards.
			vec2 bulge = normalize(vec2(side * mix(0.1, 1.3, turn), -1.0));
			float bend = dot(off / max(length(off), 0.001), bulge);
			float thickness = mix(0.03, 0.085, size) * smoothstep(-0.1, 0.95, bend) * (1.0 - age * 1.5);
			float edge = abs(length(off * vec2(1.0, 1.25)) - radius) - thickness;
			float soft = max(fwidth(spot.x) + fwidth(spot.y), 0.01) * 0.5;
			// Some last longer than others.
			float gone = mix(0.08, 0.3, chance(cell + 11.3));
			curls = max(curls, (1.0 - smoothstep(-soft, soft, edge)) * smoothstep(0.004, 0.02, thickness) * (1.0 - smoothstep(gone * 0.7, gone, age)));
		}
	}

	// Churned water right at the stern, which closes again at once.
	float inside = 1.0 - smoothstep(0.3, 0.95, abs(UV.x) + ragged * 0.3);
	float cells = texture(foam_cells, world_pos.xz * 0.11 + ragged * 0.05).r;
	float lace_width = inside * 0.36 * pow(max(1.0 - age * 17.0, 0.0), 1.3);
	float lace_soft = max(fwidth(cells), 0.015);
	float lace = (1.0 - smoothstep(lace_width - lace_soft, lace_width + lace_soft, cells)) * smoothstep(0.0, 0.04, lace_width);

	ALBEDO = foam_color;
	EMISSION = foam_color * 0.75 * daylight;
	ALPHA = max(curls, lace) * COLOR.a * opacity;
}

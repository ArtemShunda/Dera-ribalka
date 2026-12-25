shader_type spatial;
render_mode cull_disabled, depth_draw_never, ambient_light_disabled, specular_disabled;

// Foam trail built by wake.gd. UV.x runs from -1 to 1 across the trail, UV.y is metres
// travelled, COLOR.r is age from 0 to 1 and COLOR.a is strength.

uniform sampler2D foam_noise : repeat_enable, filter_linear_mipmap_anisotropic;
// Cell pattern whose dark edges become the lacy foam lines, as in the sea shader.
uniform sampler2D foam_cells : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 foam_color : source_color = vec3(0.86, 0.9, 0.83);
// Length in metres of the curved strokes along the edges.
uniform float stroke_length = 4.5;
uniform float opacity : hint_range(0.0, 1.0) = 0.85;

// The brightness and colour of the day; white is the golden hour.
uniform vec3 daylight = vec3(1.0);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float age = COLOR.r;
	float travelled = UV.y;
	float side = UV.x < 0.0 ? 0.23 : 0.71;
	float loose = smoothstep(-0.05, 0.16, age);

	// The trail wanders more the older it gets, differently on each side.
	float slow = textureLod(foam_noise, vec2(travelled * 0.012, side), 0.0).r - 0.5;
	float quick = textureLod(foam_noise, vec2(travelled * 0.05, side + 0.4), 0.0).r - 0.5;
	float ragged = texture(foam_noise, world_pos.xz * 0.12).r - 0.5;
	float across = abs(UV.x) + (slow * 0.35 + quick * 0.25 + ragged * 0.28) * loose;

	// Edges: two overlapping rows of strokes that peel away outwards and taper at both ends.
	float strokes = 0.0;
	float edge_soft = max(fwidth(across), 0.01);
	for (int row = 0; row < 2; row++) {
		float place = travelled / stroke_length + slow * 1.5 + side + float(row) * 0.5;
		float stroke = 1.0 - fract(place);
		// Every stroke gets its own size.
		float size = textureLod(foam_noise, vec2(floor(place) * 0.137, side + float(row) * 0.31), 0.0).r;
		float line = mix(0.58, 0.46 + 0.42 * pow(stroke, 1.6), loose) + (size - 0.5) * 0.15 * loose;
		float thickness = sin(PI * pow(stroke, 0.7)) * mix(0.03, 0.11, size) * (1.0 - age * 0.7);
		float edge = abs(across - line) - thickness;
		strokes = max(strokes, (1.0 - smoothstep(-edge_soft, edge_soft, edge)) * smoothstep(0.004, 0.012, thickness));
	}

	// Middle: churned water at the stern that opens up into lace and thins out.
	float inside = 1.0 - smoothstep(0.1, 0.68, across);
	float cells = texture(foam_cells, world_pos.xz * 0.075 + ragged * 0.05).r;
	float lace_width = inside * 0.36 * pow(1.0 - age, 2.0) * (0.75 + quick);
	float lace_soft = max(fwidth(cells), 0.015);
	float lace = (1.0 - smoothstep(lace_width - lace_soft, lace_width + lace_soft, cells)) * smoothstep(0.0, 0.04, lace_width);

	ALBEDO = foam_color;
	EMISSION = foam_color * 0.75 * daylight;
	ALPHA = max(strokes, lace) * (1.0 - smoothstep(0.7, 1.0, age)) * COLOR.a * opacity;
}

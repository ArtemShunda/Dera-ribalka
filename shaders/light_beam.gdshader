shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// The beam of a lighthouse: a faint cone of lit air. UV.y runs from the lamp (0) to the far end (1).

uniform vec3 color : source_color = vec3(1.0, 0.86, 0.62);
uniform float strength = 0.0;
// It fades between these distances from the eye, so that it never sweeps across the whole view.
uniform vec2 near_fade = vec2(12.0, 60.0);

// How far the beam gets until a mountain is in its way: directions from left to right, slopes from low to high.
uniform sampler2D free_way : filter_linear, repeat_enable;
uniform vec2 slope_range = vec2(-0.125, 0.025);
// How the beam is turned on the island.
uniform mat3 turn = mat3(1.0);
// It fades out inside of the mountain, over this many metres.
const float FADE = 4.0;

varying vec3 spot;

void vertex() {
	spot = turn * VERTEX;
}

float passes() {
	float away = length(spot.xz);
	float slope = (spot.y / max(away, 0.01) - slope_range.x) / (slope_range.y - slope_range.x);
	// Not beyond the middle of the outer rows, as the picture repeats.
	float row = 0.5 / float(textureSize(free_way, 0).y);
	float free = texture(free_way, vec2(atan(spot.z, spot.x) / TAU, clamp(slope, row, 1.0 - row))).r;
	return 1.0 - smoothstep(free, free + FADE, away);
}

void fragment() {
	// Thin at its outline and thicker in the middle, so it has no hard edge.
	float middle = abs(dot(normalize(NORMAL), VIEW));
	ALBEDO = color;
	ALPHA = strength * middle * middle * pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.6) * smoothstep(near_fade.x, near_fade.y, length(VERTEX)) * passes();
}

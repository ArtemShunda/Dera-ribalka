shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// The beam of a lighthouse: a faint cone of lit air. UV.y runs from the lamp (0) to the far end (1).

uniform vec3 color : source_color = vec3(1.0, 0.86, 0.62);
uniform float strength = 0.0;
// It fades between these distances from the eye, so that it never sweeps across the whole view.
uniform vec2 near_fade = vec2(12.0, 60.0);

void fragment() {
	// Thin at its outline and thicker in the middle, so it has no hard edge.
	float middle = abs(dot(normalize(NORMAL), VIEW));
	ALBEDO = color;
	ALPHA = strength * middle * middle * pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.6) * smoothstep(near_fade.x, near_fade.y, length(VERTEX));
}

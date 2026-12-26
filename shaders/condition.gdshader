shader_type canvas_item;

// Lies over the whole picture while the player is hurt or starving: the colours fade and the edges darken.
// See condition_view.gd.

uniform sampler2D picture : hint_screen_texture, filter_linear, repeat_disable;
uniform float gloom : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 color = texture(picture, SCREEN_UV).rgb;
	float grey = dot(color, vec3(0.3, 0.59, 0.11));
	float edge = smoothstep(mix(0.75, 0.3, gloom), 1.15, length((UV - 0.5) * vec2(1.9, 1.7)));
	color = mix(color, vec3(grey), gloom * 0.7);
	COLOR = vec4(color * (1.0 - edge * gloom * 0.92), 1.0);
}

shader_type spatial;
render_mode unshaded;

// Lit windows, lanterns and lamps. sky_weather.gd gives them a thinner fog than the rest of the
// world, so at night they are the beacons to steer by.

uniform float brightness = 1.0;
uniform vec3 fog_color : source_color = vec3(0.88, 0.66, 0.48);
uniform float fog_begin = 25.0;
uniform float fog_end = 330.0;
uniform float fog_curve = 0.8;

void fragment() {
	vec3 color = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(0.04045, COLOR.rgb));
	ALBEDO = color * brightness;
	float away = clamp((length(VERTEX) - fog_begin) / (fog_end - fog_begin), 0.0, 1.0);
	FOG = vec4(fog_color, pow(away, fog_curve));
}

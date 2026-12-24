shader_type sky;

// Evening sky: soft gradient and a low glowing sun. The sun follows the scene's
// DirectionalLight3D. Clouds are separate 3D models, see clouds.gd.

group_uniforms gradient;
uniform vec3 top_color : source_color = vec3(0.16, 0.29, 0.4);
uniform vec3 middle_color : source_color = vec3(0.5, 0.52, 0.53);
uniform vec3 horizon_color : source_color = vec3(0.9, 0.68, 0.49);
uniform vec3 below_color : source_color = vec3(0.1, 0.17, 0.2);

group_uniforms sun;
uniform vec3 sun_core_color : source_color = vec3(1.0, 0.95, 0.8);
uniform vec3 sun_rim_color : source_color = vec3(1.0, 0.76, 0.42);
uniform vec3 glow_color : source_color = vec3(1.0, 0.58, 0.28);
uniform float sun_size_degrees = 2.6;
uniform float glow_strength : hint_range(0.0, 2.0) = 0.7;

void sky() {
	vec3 dir = EYEDIR;
	float up = max(dir.y, 0.0);
	vec3 to_sun = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.0, 1.0, 0.0);
	float from_sun = degrees(acos(clamp(dot(dir, to_sun), -1.0, 1.0)));

	vec3 color = mix(horizon_color, middle_color, smoothstep(0.0, 0.32, up));
	color = mix(color, top_color, smoothstep(0.2, 0.85, up));

	// Tight glow around the disc, and a wide one that hugs the horizon.
	float tight = exp(-max(from_sun - sun_size_degrees, 0.0) / 4.5);
	float wide = exp(-from_sun / 24.0) * (1.0 - smoothstep(0.1, 0.6, up));
	color = mix(color, glow_color, clamp(wide * 0.6 * glow_strength, 0.0, 1.0));
	color += sun_rim_color * tight * 0.45 * glow_strength;

	// Bright core that warms towards a slightly soft edge.
	float disc = 1.0 - smoothstep(sun_size_degrees - 0.2, sun_size_degrees + 0.15, from_sun);
	vec3 sun = mix(sun_core_color * 1.7, sun_rim_color * 1.4, pow(clamp(from_sun / sun_size_degrees, 0.0, 1.0), 3.0));
	color = mix(color, sun, disc);

	COLOR = mix(color, below_color, smoothstep(0.0, 0.25, -dir.y));
}

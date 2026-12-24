shader_type sky;

// Painted evening sky: soft gradient, large low sun and drifting clouds.
// The sun follows the scene's DirectionalLight3D.

group_uniforms gradient;
uniform vec3 top_color : source_color = vec3(0.13, 0.23, 0.34);
uniform vec3 middle_color : source_color = vec3(0.4, 0.45, 0.5);
uniform vec3 horizon_color : source_color = vec3(0.82, 0.62, 0.46);
uniform vec3 below_color : source_color = vec3(0.1, 0.17, 0.2);

group_uniforms sun;
uniform vec3 sun_color : source_color = vec3(1.0, 0.82, 0.55);
uniform vec3 glow_color : source_color = vec3(1.0, 0.5, 0.25);
uniform float sun_size_degrees = 2.4;
uniform float glow_strength = 0.55;

group_uniforms clouds;
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform vec3 cloud_light : source_color = vec3(0.98, 0.76, 0.58);
uniform vec3 cloud_shadow : source_color = vec3(0.5, 0.45, 0.48);
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.5;
uniform float cloud_softness = 0.16;
uniform float cloud_scale = 0.09;
uniform float cloud_speed = 0.002;

float cloud_density(vec2 uv) {
	vec2 drift = vec2(1.0, 0.35) * TIME * cloud_speed;
	return texture(cloud_noise, uv + drift).r * 0.68 + texture(cloud_noise, uv * 2.9 + drift * 1.8).r * 0.32;
}

void sky() {
	vec3 dir = EYEDIR;
	float up = max(dir.y, 0.0);
	vec3 to_sun = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.0, 1.0, 0.0);
	float facing = dot(dir, to_sun);

	vec3 color = mix(horizon_color, middle_color, smoothstep(0.0, 0.28, up));
	color = mix(color, top_color, smoothstep(0.2, 0.85, up));

	// Warm glow spreading along the horizon around the sun.
	float glow = pow(max(facing, 0.0), 5.0) * (1.0 - smoothstep(0.0, 0.6, up));
	color += glow_color * glow * glow_strength;

	float radius = radians(sun_size_degrees);
	float disc = smoothstep(cos(radius), cos(radius * 0.9), facing);
	color = mix(color, sun_color * 1.6, disc);

	if (dir.y > 0.0) {
		// Flat cloud layer, stretched towards the horizon.
		vec2 uv = dir.xz / (dir.y + 0.12) * cloud_scale;
		float density = cloud_density(uv);
		float edge = 1.0 - cloud_cover;
		float cloud = smoothstep(edge, edge + cloud_softness, density) * smoothstep(0.02, 0.16, dir.y);
		// Thinner towards the sun means that side is lit.
		float toward_sun = cloud_density(uv + normalize(to_sun.xz + vec2(0.0001)) * 0.02);
		float lit = clamp(0.45 + (density - toward_sun) * 3.0 + max(facing, 0.0) * 0.25, 0.0, 1.0);
		vec3 cloud_color = mix(cloud_shadow, cloud_light, lit) + glow_color * glow * 0.25;
		color = mix(color, cloud_color, cloud * mix(0.85, 0.35, disc));
	}

	COLOR = mix(color, below_color, smoothstep(0.0, 0.25, -dir.y));
}

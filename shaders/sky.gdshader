shader_type sky;

// Illustrated evening sky: soft gradient, flat sun with halo rings, and chunky
// clouds built from circles. The sun follows the scene's DirectionalLight3D.

group_uniforms gradient;
uniform vec3 top_color : source_color = vec3(0.16, 0.29, 0.4);
uniform vec3 middle_color : source_color = vec3(0.5, 0.52, 0.53);
uniform vec3 horizon_color : source_color = vec3(0.9, 0.68, 0.49);
uniform vec3 below_color : source_color = vec3(0.1, 0.17, 0.2);

group_uniforms sun;
uniform vec3 sun_color : source_color = vec3(1.0, 0.88, 0.62);
uniform vec3 halo_color : source_color = vec3(1.0, 0.66, 0.4);
uniform float sun_size_degrees = 4.0;
uniform float halo_strength : hint_range(0.0, 1.0) = 0.3;

group_uniforms clouds;
uniform vec3 cloud_light : source_color = vec3(0.98, 0.83, 0.66);
uniform vec3 cloud_body : source_color = vec3(0.83, 0.65, 0.57);
uniform vec3 cloud_base : source_color = vec3(0.64, 0.51, 0.51);
uniform float cloud_amount : hint_range(0.0, 1.0) = 0.65;
uniform float cloud_speed = 0.004;

const int PUFFS = 5;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Distance to a cloud made of a row of circles, cut flat at the bottom.
float cloud_shape(vec2 p, float seed) {
	float d = 10.0;
	for (int i = 0; i < PUFFS; i++) {
		float side = float(i - 2);
		float r = mix(0.38, 0.72, hash(vec2(seed, float(i)))) * (1.0 - 0.2 * abs(side));
		vec2 center = vec2(side * 0.55 + (hash(vec2(float(i), seed)) - 0.5) * 0.25, r * 0.35);
		d = min(d, length(p - center) - r);
	}
	return max(d, -p.y);
}

// One ring of clouds around the horizon. x is the angle around, y the height, in radians.
vec3 cloud_ring(vec3 color, vec2 view, float sun_angle, float count, float height, float size, float layer) {
	float width = TAU / count;
	float x = (view.x + TIME * cloud_speed / layer) / width;
	for (int i = -1; i <= 1; i++) {
		float cell = floor(x) + float(i);
		float seed = mod(cell, count) + layer * 37.0;
		if (hash(vec2(seed, 5.3)) > cloud_amount) {
			continue;
		}
		float scale = size * mix(0.65, 1.25, hash(vec2(seed, 9.1)));
		vec2 center = vec2(cell + 0.5 + (hash(vec2(seed, 2.7)) - 0.5) * 0.5, height + hash(vec2(seed, 7.7)) * 0.1);
		vec2 p = vec2((x - center.x) * width, view.y - center.y) / scale;
		float soft = 0.004 / scale;
		float inside = 1.0 - smoothstep(-soft, soft, cloud_shape(p, seed));
		// The side with no more cloud between it and the sun gets the light tone.
		float to_sun = mod(sun_angle - view.x + PI, TAU) - PI;
		vec2 light = normalize(vec2(clamp(to_sun * 2.0, -1.0, 1.0), 0.9)) * 0.17;
		float shaded = 1.0 - smoothstep(-soft, soft, cloud_shape(p + light, seed));
		float base = 1.0 - smoothstep(0.13 - soft, 0.13 + soft, p.y);
		vec3 tone = mix(mix(cloud_light, cloud_body, shaded), cloud_base, base);
		color = mix(color, tone, inside * 0.95);
	}
	return color;
}

void sky() {
	vec3 dir = EYEDIR;
	float up = max(dir.y, 0.0);
	vec3 to_sun = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.0, 1.0, 0.0);

	vec3 color = mix(horizon_color, middle_color, smoothstep(0.0, 0.32, up));
	color = mix(color, top_color, smoothstep(0.2, 0.85, up));

	// Flat disc with two flat halo rings.
	float from_sun = degrees(acos(clamp(dot(dir, to_sun), -1.0, 1.0)));
	float edge = 0.08;
	float outer = 1.0 - smoothstep(-edge, edge, from_sun - sun_size_degrees * 3.4);
	float inner = 1.0 - smoothstep(-edge, edge, from_sun - sun_size_degrees * 2.0);
	float disc = 1.0 - smoothstep(-edge, edge, from_sun - sun_size_degrees);
	color = mix(color, halo_color, outer * halo_strength * 0.5);
	color = mix(color, halo_color, inner * halo_strength);
	color = mix(color, sun_color, disc);

	vec2 view = vec2(atan(dir.x, dir.z), asin(clamp(dir.y, -1.0, 1.0)));
	float sun_angle = atan(to_sun.x, to_sun.z);
	color = cloud_ring(color, view, sun_angle, 13.0, 0.05, 0.085, 2.0);
	color = cloud_ring(color, view, sun_angle, 8.0, 0.22, 0.16, 1.0);

	COLOR = mix(color, below_color, smoothstep(0.0, 0.25, -dir.y));
}

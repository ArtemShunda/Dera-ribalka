shader_type sky;

// Stylised sky: soft gradient, a low glowing sun and flat 2D clouds in a few solid tones.
// The sun or moon follows the scene's DirectionalLight3D. sky_weather.gd sets the colours.

group_uniforms gradient;
uniform vec3 top_color : source_color = vec3(0.16, 0.29, 0.4);
uniform vec3 middle_color : source_color = vec3(0.5, 0.52, 0.53);
uniform vec3 horizon_color : source_color = vec3(0.9, 0.68, 0.49);
uniform vec3 below_color : source_color = vec3(0.1, 0.17, 0.2);
// What the haze over the sea turns everything far away into: the colour of the fog.
uniform vec3 haze_color : source_color = vec3(0.88, 0.66, 0.48);

group_uniforms sun;
uniform vec3 sun_core_color : source_color = vec3(1.0, 0.95, 0.8);
uniform vec3 sun_rim_color : source_color = vec3(1.0, 0.76, 0.42);
uniform vec3 glow_color : source_color = vec3(1.0, 0.58, 0.28);
uniform float sun_size_degrees = 2.6;
uniform float glow_strength : hint_range(0.0, 2.0) = 0.7;

group_uniforms night;
// 1 draws the moon instead of the sun.
uniform float moon : hint_range(0.0, 1.0) = 0.0;
uniform float star_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec3 moon_color : source_color = vec3(0.93, 0.94, 0.86);
uniform vec3 moon_mark : source_color = vec3(0.74, 0.78, 0.76);

// The night fog that swallows the horizon.
uniform float murk : hint_range(0.0, 1.0) = 0.0;

group_uniforms weather;
// 0 is a clear sky, 1 is fully overcast.
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.31;
// 0 is fair weather, 1 is a dark storm.
uniform float gloom : hint_range(0.0, 1.0) = 0.0;
uniform vec3 storm_sky : source_color = vec3(0.27, 0.32, 0.36);
uniform vec3 storm_cloud : source_color = vec3(0.2, 0.23, 0.27);

group_uniforms clouds;
// Broad cloud shapes, and round cells that give them a puffy outline.
uniform sampler2D cloud_shapes : repeat_enable, filter_linear;
uniform sampler2D cloud_puffs : repeat_enable, filter_linear;
uniform vec3 cloud_light : source_color = vec3(1.0, 0.86, 0.68);
uniform vec3 cloud_body : source_color = vec3(0.86, 0.68, 0.58);
uniform vec3 cloud_shade : source_color = vec3(0.68, 0.55, 0.55);
uniform float cloud_scale = 0.13;
uniform vec2 cloud_wind = vec2(0.0016, 0.0006);

float cloud_density(vec2 uv) {
	float shape = textureLod(cloud_shapes, uv, 0.0).r;
	float puffs = 1.0 - textureLod(cloud_puffs, uv * 2.3, 0.0).r;
	// Torn, slightly streaky edges instead of round ones.
	float torn = textureLod(cloud_shapes, uv * vec2(4.7, 7.9) + 0.23, 0.0).r;
	float frayed = textureLod(cloud_shapes, uv * vec2(13.0, 21.0) + 0.57, 0.0).r;
	return shape * 0.78 + puffs * 0.07 + torn * 0.11 + frayed * 0.045 + 0.01;
}

// A flat sheet of clouds overhead, cut into solid tones.
vec3 cloud_layer(vec3 color, vec3 dir, vec3 to_sun, float scale, float cover, vec2 offset) {
	vec2 uv = dir.xz / (dir.y + 0.22) * scale + offset + cloud_wind * TIME * scale / cloud_scale;
	float edge = mix(0.86, 0.12, cover);
	// In fair weather the clouds leave a gap around the sun.
	edge += 0.2 * smoothstep(0.95, 0.995, dot(dir, to_sun)) * (1.0 - smoothstep(0.35, 0.7, cover));
	float density = cloud_density(uv);
	float soft = 0.006;
	float inside = smoothstep(edge - soft, edge + soft, density);
	// Less cloud on the sun's side means this part catches the light.
	vec2 sunward = normalize(to_sun.xz + vec2(0.0001)) * 0.028 * scale / cloud_scale;
	float lit = 1.0 - smoothstep(edge + 0.02 - soft, edge + 0.02 + soft, cloud_density(uv + sunward));
	float thick = smoothstep(edge + 0.13 - soft, edge + 0.13 + soft, density);

	vec3 tone = mix(cloud_body, cloud_shade, thick);
	tone = mix(tone, cloud_light, lit);
	vec3 storm_tone = storm_cloud * mix(mix(1.25, 0.9, thick), 1.6, lit);
	tone = mix(tone, storm_tone, gloom);
	// Clouds sink into the haze at the horizon.
	vec3 haze = mix(horizon_color, storm_sky, gloom);
	tone = mix(haze, tone, smoothstep(0.0, 0.22, dir.y));
	return mix(color, tone, inside * smoothstep(0.015, 0.07, dir.y));
}

// A few small, still stars in flat colour. The sky is cut into the six sides of a cube, so
// they are spread evenly.
float stars(vec3 dir) {
	vec3 size = abs(dir);
	float longest = max(size.x, max(size.y, size.z));
	vec2 side = longest == size.y ? dir.xz / size.y : (longest == size.x ? dir.zy / size.x + 7.0 : dir.xy / size.z + 13.0);
	vec2 place = side * 17.0;
	vec2 cell = floor(place);
	vec3 chance = fract(sin(vec3(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)), dot(cell, vec2(419.2, 371.9)))) * 43758.5453);
	float radius = mix(0.018, 0.055, chance.z * chance.z * chance.z) * step(0.45, fract(chance.x * 57.0));
	float away = length(fract(place) - 0.2 - chance.xy * 0.6);
	return (1.0 - smoothstep(radius * 0.7, radius, away)) * mix(0.55, 1.0, chance.z);
}

void sky() {
	vec3 dir = EYEDIR;
	float up = max(dir.y, 0.0);
	vec3 to_sun = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.0, 1.0, 0.0);
	float from_sun = degrees(acos(clamp(dot(dir, to_sun), -1.0, 1.0)));

	vec3 color = mix(horizon_color, middle_color, smoothstep(0.0, 0.32, up));
	color = mix(color, top_color, smoothstep(0.2, 0.85, up));

	color = mix(color, storm_sky * mix(1.1, 0.75, up), gloom);
	float sun_strength = 1.0 - gloom;
	color += vec3(0.75, 0.8, 0.8) * stars(dir) * star_amount * sun_strength * smoothstep(0.03, 0.3, up);

	// Tight glow around the disc, and a wide one that hugs the horizon.
	float tight = exp(-max(from_sun - sun_size_degrees, 0.0) / 4.5);
	float wide = exp(-from_sun / 24.0) * (1.0 - smoothstep(0.1, 0.6, up));
	color = mix(color, glow_color, clamp(wide * 0.6 * glow_strength, 0.0, 1.0) * sun_strength);
	color += mix(sun_rim_color, glow_color, moon) * tight * 0.45 * glow_strength * sun_strength;

	// Bright core that warms towards a slightly soft edge.
	float disc = 1.0 - smoothstep(sun_size_degrees - 0.2, sun_size_degrees + 0.15, from_sun);
	vec3 sun = mix(sun_core_color * 1.7, sun_rim_color * 1.4, pow(clamp(from_sun / sun_size_degrees, 0.0, 1.0), 3.0));
	// The moon is a flat pale disc with three darker marks.
	vec3 right = normalize(cross(to_sun, vec3(0.0, 1.0, 0.001)));
	vec2 on_disc = vec2(dot(dir, right), dot(dir, cross(right, to_sun))) * 57.3 / sun_size_degrees;
	float mark = 1.0 - smoothstep(0.27, 0.3, length(on_disc - vec2(-0.32, 0.28)));
	mark = max(mark, 1.0 - smoothstep(0.17, 0.2, length(on_disc - vec2(0.34, 0.02))));
	mark = max(mark, 1.0 - smoothstep(0.13, 0.16, length(on_disc - vec2(-0.12, -0.45))));
	sun = mix(sun, mix(moon_color, moon_mark, mark), moon);
	color = mix(color, sun, disc * sun_strength);

	if (dir.y > 0.0) {
		color = cloud_layer(color, dir, to_sun, cloud_scale * 1.7, cloud_cover * 0.85, vec2(0.37, 0.61));
		color = cloud_layer(color, dir, to_sun, cloud_scale, cloud_cover, vec2(0.0));
	}

	color = mix(color, haze_color, murk * (1.0 - smoothstep(0.04, 0.42, up)));
	// The lowest strip of the sky is haze and nothing else, so the sea melts into it without an edge.
	color = mix(haze_color, color, smoothstep(0.0, 0.1, up));
	COLOR = mix(color, below_color, smoothstep(0.08, 0.35, -dir.y));
}

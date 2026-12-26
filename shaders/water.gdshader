shader_type spatial;
// Reading the depth texture makes this a transparent material, which would not hide waves behind waves.
render_mode ambient_light_disabled, depth_draw_always;

// Smooth illustrated sea in flat colours. sea.gd supplies the waves and the clock, so gameplay code
// can compute exactly the same surface height as the one drawn here.

const int WAVE_COUNT = 4;

group_uniforms colors;
// Reserved for special places (a tropical area); the default sea starts at coast_color.
uniform vec3 shallow_color : source_color = vec3(0.17, 0.46, 0.47);
uniform vec3 coast_color : source_color = vec3(0.09, 0.33, 0.38);
uniform vec3 deep_color : source_color = vec3(0.045, 0.2, 0.26);
uniform vec3 abyss_color : source_color = vec3(0.02, 0.09, 0.13);
// Far away the sea turns into this pale colour, and near the camera it is dark and muted.
uniform vec3 far_color : source_color = vec3(0.45, 0.6, 0.63);
// How much of that there is. 0 gives the same colour at every distance.
uniform float distance_tones : hint_range(0.0, 1.0) = 0.0;
// Where the dark water begins to turn pale, and where it is palest, in metres.
uniform vec2 tone_distances = vec2(9.0, 190.0);
// Bright water over ground that is close to the surface: a narrow band around rocks, reefs and
// islands, which fades into the dark water. Lighter right at the shore.
uniform vec3 shelf_color : source_color = vec3(0.17, 0.42, 0.49);
// Depths in metres at which the two parts end.
uniform vec2 shelf_depths = vec2(1.9, 4.4);
uniform float shallows : hint_range(0.0, 1.0) = 0.0;
// The depth of the ground in metres, and the part of the world it covers (x, z, width, length).
uniform sampler2D ground_map : repeat_disable, filter_linear;
uniform vec4 ground_area = vec4(0.0, 0.0, 1.0, 1.0);
// How gradually one depth level turns into the next.
uniform float border_softness : hint_range(0.01, 0.5) = 0.15;
uniform vec3 foam_color : source_color = vec3(0.86, 0.9, 0.83);
uniform vec3 glint_color : source_color = vec3(1.0, 0.82, 0.58);

group_uniforms surface;
uniform sampler2D surface_noise : repeat_enable, filter_linear_mipmap_anisotropic;
// Cell pattern whose dark edges become the lacy foam lines.
uniform sampler2D foam_cells : repeat_enable, filter_linear_mipmap_anisotropic;
// How much of the sea is covered in torn scraps of foam, and how solid they are.
uniform float foam_patches : hint_range(0.0, 1.0) = 0.3;
uniform float foam_opacity : hint_range(0.0, 1.0) = 0.55;
uniform float dash_amount : hint_range(0.0, 1.0) = 0.06;
// How many sun flecks glitter on the water.
uniform float glint_amount : hint_range(0.0, 1.0) = 0.3;
// Foam where the ground is less than this many metres below the surface. 0 turns it off.
uniform float foam_width : hint_range(0.0, 3.0) = 0.0;

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
// Everything solid that was drawn before the water: the seabed, rocks, hulls and fish.
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
// How many metres deep one can see into the water.
uniform float clarity = 15.0;

// Set by sea.gd. Each wave is (direction x, direction z, wavelength, amplitude).
uniform vec4 waves[WAVE_COUNT];
uniform float wave_time = 0.0;
// The crossing waves of a storm, how much of them there is, and the calm water
// around islands (x, z, radius) that they stay out of.
uniform vec4 storm_waves[WAVE_COUNT];
uniform float chop = 0.0;
uniform vec3 havens[8];
uniform int haven_count = 0;
uniform float haven_fade = 55.0;
// They die down between these distances from the middle of the water.
uniform vec2 storm_sight = vec2(280.0, 380.0);
uniform vec2 sea_middle = vec2(0.0);
// Multiplies the height of the waves.
uniform float swell = 1.0;
// The brightness and colour of the day; white is the golden hour. The sea makes its own light.
uniform vec3 daylight = vec3(1.0);
// How dark shadows on the water are.
uniform float shadows : hint_range(0.0, 1.0) = 1.0;
// 0 is dry, 1 is a downpour.
uniform float rain = 0.0;
// Depth in metres for the whole world, centred on the origin.
uniform sampler2D depth_map : repeat_disable, filter_linear;
uniform float depth_map_size = 1.0;
// No shore foam around the boat, which would look like an outline.
uniform vec3 boat_position = vec3(0.0, -1000.0, 0.0);
uniform float boat_size = 1.0;
// The hold under an open hatch reaches down to the waves, but no water gets in. Leads from the world into it.
uniform mat4 to_hatch = mat4(1.0);
// Half its width and length. 0 for a boat without one.
uniform vec2 hatch_reach = vec2(0.0);
// The same for the nearest floating things: x, z and size.
uniform vec3 floating_things[16];
uniform int floating_count = 0;
uniform vec3 level_depths = vec3(15.0, 40.0, 80.0);

varying vec3 world_pos;
varying vec3 wave_normal;
varying float glint_noise;
// 1 on the tops of storm waves.
varying float crest;
// Light and dark sides of storm waves: below 0 is dark. 0 in fair weather.
varying float relief;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float height = 0.0;
	vec2 slope = vec2(0.0);
	for (int i = 0; i < WAVE_COUNT; i++) {
		float k = TAU / max(waves[i].z, 0.001);
		float phase = dot(waves[i].xy, world_pos.xz) * k - sqrt(9.8 * k) * wave_time;
		height += waves[i].w * sin(phase);
		slope += waves[i].xy * waves[i].w * k * cos(phase);
	}
	height *= swell;
	slope *= swell;
	float roughness = chop * (1.0 - smoothstep(storm_sight.x, storm_sight.y, distance(world_pos.xz, sea_middle)));
	for (int i = 0; i < haven_count; i++) {
		roughness = min(roughness, chop * smoothstep(0.0, haven_fade, distance(world_pos.xz, havens[i].xy) - havens[i].z));
	}
	if (roughness > 0.0) {
		for (int i = 0; i < WAVE_COUNT; i++) {
			float k = TAU / max(storm_waves[i].z, 0.001);
			float phase = dot(storm_waves[i].xy, world_pos.xz) * k - sqrt(9.8 * k) * wave_time;
			height += storm_waves[i].w * sin(phase) * roughness;
			slope += storm_waves[i].xy * storm_waves[i].w * k * cos(phase) * roughness;
		}
	}
	crest = roughness * smoothstep(0.35, 1.6, height);
	relief = roughness * clamp(height * 0.3 + dot(slope, vec2(0.8, 0.6)) * 1.5, -1.0, 1.0);
	VERTEX.y += height;
	world_pos.y += height;
	wave_normal = vec3(-slope.x, 1.0, -slope.y);
}

// 0 on the shallow side of a border, 1 on the deep side.
float level_border(float depth, float border) {
	return smoothstep(border * (1.0 - border_softness), border * (1.0 + border_softness), depth);
}

// Rings where raindrops hit the water, one in each cell at a time.
float drop_rings(vec2 uv, float speed) {
	vec2 cell = floor(uv);
	float chance = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
	float beat = wave_time * speed + chance * 9.0;
	float age = fract(beat);
	float place = fract(sin(dot(cell + floor(beat), vec2(269.5, 183.3))) * 43758.5453);
	vec2 middle = vec2(0.3) + vec2(place, fract(place * 37.0)) * 0.4;
	float edge = abs(length(fract(uv) - middle) - age * 0.28);
	return (1.0 - smoothstep(0.018, 0.034, edge)) * (1.0 - age) * step(chance, rain);
}

// The spot behind the water on the screen, seen from the camera (xyz). w is 0 for the empty sky.
vec4 spot_behind(vec2 screen, mat4 inverse_projection) {
	float raw = texture(depth_texture, screen).r;
	vec4 spot = inverse_projection * vec4(screen * 2.0 - 1.0, raw, 1.0);
	return vec4(spot.xyz / max(spot.w, 0.000001), step(0.0000001, raw));
}

void fragment() {
	if (hatch_reach.x > 0.0) {
		vec3 in_hatch = abs((to_hatch * vec4(world_pos, 1.0)).xyz);
		if (in_hatch.x < hatch_reach.x && in_hatch.z < hatch_reach.y && in_hatch.y < 1.0) {
			discard;
		}
	}
	vec2 uv = world_pos.xz;
	float dist = length(VERTEX);
	float near = 1.0 - smoothstep(40.0, 160.0, dist);
	vec2 drift = vec2(0.006, 0.003) * wave_time;
	float fine = texture(surface_noise, uv * vec2(0.06, 0.12) - drift * 1.5).r;

	// Only depth decides how dark the water is: four levels with soft borders.
	float depth = texture(depth_map, uv / depth_map_size + 0.5).r;
	vec3 color = mix(shallow_color, coast_color, level_border(depth, level_depths.x));
	color = mix(color, deep_color, level_border(depth, level_depths.y));
	color = mix(color, abyss_color, level_border(depth, level_depths.z));

	// Dark and muted near the camera, paler towards the horizon. Seen from high above it stays darker.
	float away = smoothstep(log(tone_distances.x), log(tone_distances.y), log(max(dist, 0.1)));
	float steep = clamp((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).y, 0.0, 1.0);
	vec3 toned = mix(vec3(dot(color, vec3(0.25, 0.6, 0.15))), color, 0.88);
	// Broad, soft patches, so that no large area is one flat colour.
	float broad = texture(surface_noise, uv * vec2(0.0021, 0.0034) + drift * 0.15).r;
	toned *= mix(0.84, 1.14, smoothstep(0.38, 0.62, broad));
	toned *= mix(0.46, 1.0, smoothstep(0.0, 0.6, away));
	toned = mix(toned, far_color, away * away * pow(1.0 - steep, 3.0) * 0.72);
	// Not at night, when the lamps need water that takes their light.
	float day = smoothstep(0.1, 0.5, daylight.g);
	color = mix(color, toned, distance_tones * day);

	// The edges of the shallows wander a little, as the ground does.
	float ground = texture(ground_map, (uv - ground_area.xy) / ground_area.zw).r + (broad - 0.5) * 1.4
			+ (texture(surface_noise, uv * 0.017).r - 0.5) * 1.6;
	vec2 shelf_soft = shelf_depths * vec2(0.4, 0.55);
	vec2 shelf = (1.0 - smoothstep(shelf_depths - shelf_soft, shelf_depths + shelf_soft, vec2(ground))) * shallows * (1.0 - 0.65 * chop - 0.2 * rain);
	vec3 bright = shelf_color * mix(0.85, 1.1, away);
	color = mix(color, bright, (shelf.y * 0.3 + shelf.x * 0.3) * mix(0.2, 1.0, day));

	// Flat colour would hide the shape of storm waves, so they get a dark and a light side.
	color *= 1.0 + relief * (relief < 0.0 ? 0.6 : 0.8);

	// A few solid dashes, a little lighter than the water they are on.
	float dash_edge = 1.0 - dash_amount;
	float dash_soft = max(fwidth(fine), 0.008);
	float dash = smoothstep(dash_edge - dash_soft, dash_edge + dash_soft, fine) * near;
	color = mix(color, color * 1.35 + 0.012, dash);

	// Torn scraps of drifting foam: many small ones, in loose groups, with a larger one here and there.
	vec2 foam_uv = uv + vec2(0.35, 0.18) * wave_time;
	float group = texture(surface_noise, foam_uv * vec2(0.0113, 0.0171)).r;
	float torn = texture(surface_noise, foam_uv * vec2(0.43, 0.67) + 0.37).r;
	float small = texture(surface_noise, foam_uv * vec2(0.083, 0.151) + (torn - 0.5) * 0.05).r;
	float large = texture(surface_noise, foam_uv * vec2(0.021, 0.043) + 0.61 + (torn - 0.5) * 0.02).r;
	float ragged = (torn - 0.5) * 0.36;
	// Storm waves break: broken foam on their tops.
	float storm = smoothstep(0.3, 0.8, chop);
	float more = (group - 0.5) * 0.42 + crest * mix(0.34, 0.74, storm) + storm * 0.09;
	float small_scraps = small + ragged + more - (1.02 - foam_patches);
	float large_scraps = large + ragged * 0.8 + more * 0.5 - (1.07 - foam_patches);
	float scraps = max(small_scraps, large_scraps);
	float scrap_soft = max(fwidth(scraps) * 0.7, 0.006);
	float lace = smoothstep(-scrap_soft, scrap_soft, scraps) * step(0.001, foam_patches);
	// Far away they are too fine to draw, so they fade out.
	lace *= (1.0 - smoothstep(70.0, 230.0, dist)) * mix(0.35, 1.0, day) * mix(1.0, 0.6, max(rain, 1.0 - smoothstep(0.45, 0.8, daylight.g)) * (1.0 - crest * storm));
	color = mix(color, foam_color, lace * foam_opacity);
	float covered = max(lace * foam_opacity, dash * 0.4);

	if (rain > 0.0) {
		float rings = max(drop_rings(uv * 1.1, 1.5), drop_rings(uv.yx * 1.6 + 3.7, 1.9));
		color = mix(color, color * 1.5 + 0.03, rings * (1.0 - smoothstep(12.0, 38.0, dist)));
	}

	// Ragged foam along the shores.
	float raw_depth = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw_depth, 1.0);
	float gap = world_pos.y - (INV_VIEW_MATRIX * vec4(behind.xyz / behind.w, 1.0)).y;
	float foam = 1.0 - smoothstep(0.48, 0.52, gap / max(foam_width, 0.001) + (fine - 0.5) * 1.2);
	// Edges of things in front of the water are not shores; foam there would outline them.
	foam *= step(behind.z / behind.w, VERTEX.z) * step(0.0, gap);
	foam *= step(0.001, foam_width) * smoothstep(3.2, 4.5, distance(world_pos, boat_position) / boat_size);
	if (foam > 0.0) {
		for (int i = 0; i < floating_count; i++) {
			foam *= smoothstep(1.6, 1.9, distance(world_pos.xz, floating_things[i].xy) / floating_things[i].z);
		}
	}
	color = mix(color, foam_color, foam);
	covered = max(covered, foam);

	// What lies under water shows through, less and less the deeper it is. The ripples bend it a little.
	vec2 bend = vec2(texture(surface_noise, uv * 0.022 + drift * 2.0).r, texture(surface_noise, uv.yx * 0.022 - drift * 2.0).r) - 0.5;
	vec2 through = SCREEN_UV + bend * 0.03 * clamp(gap * 0.4, 0.0, 1.0) * min(12.0 / dist, 1.0);
	vec4 under = spot_behind(through, INV_PROJECTION_MATRIX);
	if (under.z > VERTEX.z) {
		// That is something in front of the water.
		through = SCREEN_UV;
		under = spot_behind(through, INV_PROJECTION_MATRIX);
	}
	float water_above = world_pos.y - (INV_VIEW_MATRIX * vec4(under.xyz, 1.0)).y;
	float thickness = (max(water_above, 0.0) + distance(under.xyz, VERTEX) * 0.12) / (clarity * (1.0 - 0.4 * chop - 0.2 * rain));
	float clear = pow(clamp(1.0 - thickness, 0.0, 1.0), 1.5) * 0.85 * under.w * (1.0 - covered);
	// The bright water hides some of the ground, or one would only see sand.
	clear *= 1.0 - (1.0 - smoothstep(4.0, 10.0, ground)) * shallows * 0.35 * day;
	// Far away the haze would count twice.
	clear *= 1.0 - smoothstep(70.0, 220.0, dist);
	vec3 seen = texture(screen_texture, through).rgb * mix(vec3(0.62, 0.93, 0.95), vec3(0.12, 0.46, 0.54), clamp(thickness * 1.5, 0.0, 1.0));

	// Torn and lying flat like the foam, or the flecks look like white pebbles.
	glint_noise = texture(surface_noise, uv * vec2(0.16, 0.34) + drift * 3.0 + (torn - 0.5) * 0.04).r + ragged * 0.7 - 0.07;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(wave_normal), 0.0)).xyz);
	ALBEDO = color * (1.0 - clear);
	// Mostly self-coloured, so the sky and sun can't add realistic reflections.
	EMISSION = ALBEDO * 0.7 * daylight + seen * clear;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		// Clean-edged shadows, and a sun path made of solid flecks.
		float lit = smoothstep(0.45, 0.55, ATTENUATION);
		DIFFUSE_LIGHT += 0.4 * daylight * mix(1.0, lit, shadows);
		float shine = dot(NORMAL, normalize(LIGHT + VIEW));
		float glint_edge = mix(1.012, 0.955, smoothstep(0.42, 0.85, glint_noise - (1.0 - glint_amount) * 0.3));
		SPECULAR_LIGHT += glint_color * smoothstep(glint_edge - 0.001, glint_edge + 0.001, shine) * lit * 0.5;
	} else {
		// Lamps light the water like paint: matte, in its own colour, fading softly. No glossy blobs.
		// Yellow light on teal water would turn swampy green, so it is cooled down a little.
		vec3 lamp = LIGHT_COLOR * vec3(1.0, 0.82, 1.35) / PI * ATTENUATION;
		DIFFUSE_LIGHT += lamp * (0.45 + 0.55 * max(dot(NORMAL, LIGHT), 0.0)) * 1.6;
		SPECULAR_LIGHT += lamp * 0.012;
	}
}

shader_type spatial;

// Smooth stylised sea. sea.gd supplies the waves and the clock, so gameplay code
// can compute exactly the same surface height as the one drawn here.

const int WAVE_COUNT = 4;

group_uniforms colors;
uniform vec3 deep_color : source_color = vec3(0.015, 0.12, 0.16);
uniform vec3 crest_color : source_color = vec3(0.06, 0.33, 0.36);
uniform vec3 streak_color : source_color = vec3(0.3, 0.5, 0.48);
uniform vec3 foam_color : source_color = vec3(0.78, 0.84, 0.78);

group_uniforms surface;
uniform sampler2D surface_noise : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D ripple_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float ripple_strength : hint_range(0.0, 1.0) = 0.16;
uniform float streak_amount : hint_range(0.0, 1.0) = 0.4;
uniform float foam_width = 0.7;

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

// Set by sea.gd. Each wave is (direction x, direction z, wavelength, amplitude).
uniform vec4 waves[WAVE_COUNT];
uniform float wave_time = 0.0;

varying vec3 world_pos;
varying vec3 wave_normal;
varying float crest;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float height = 0.0;
	float total = 0.001;
	vec2 slope = vec2(0.0);
	for (int i = 0; i < WAVE_COUNT; i++) {
		float k = TAU / max(waves[i].z, 0.001);
		float phase = dot(waves[i].xy, world_pos.xz) * k - sqrt(9.8 * k) * wave_time;
		height += waves[i].w * sin(phase);
		slope += waves[i].xy * waves[i].w * k * cos(phase);
		total += waves[i].w;
	}
	VERTEX.y += height;
	world_pos.y += height;
	wave_normal = vec3(-slope.x, 1.0, -slope.y);
	crest = height / total;
}

void fragment() {
	vec2 uv = world_pos.xz;
	float dist = length(VERTEX);
	float near = 1.0 - smoothstep(30.0, 140.0, dist);

	// Two ripple layers drifting in different directions.
	vec2 r1 = texture(ripple_normal, uv * 0.06 + vec2(0.012, 0.008) * wave_time).xy - 0.5;
	vec2 r2 = texture(ripple_normal, uv * 0.11 - vec2(0.009, 0.014) * wave_time).xy - 0.5;
	vec2 ripple = (r1 + r2) * 2.0 * ripple_strength * mix(0.3, 1.0, near);
	vec3 n = normalize(normalize(wave_normal) + vec3(ripple.x, 0.0, ripple.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	// Short painted light dashes, gathered in loose patches near the crests.
	float n1 = texture(surface_noise, uv * vec2(0.035, 0.09) + vec2(0.008, 0.004) * wave_time).r;
	float n2 = texture(surface_noise, uv * vec2(0.05, 0.13) - vec2(0.005, 0.009) * wave_time).r;
	float patches = texture(surface_noise, uv * 0.017 + vec2(0.003, -0.002) * wave_time).r;
	float ridge = 1.0 - abs(n1 - n2) * 9.0;
	float streak = smoothstep(0.55, 0.9, ridge) * smoothstep(0.48, 0.62, patches)
			* smoothstep(-0.5, 0.6, crest) * near;

	vec3 color = mix(deep_color, crest_color, smoothstep(-0.9, 0.9, crest + (n1 - 0.5) * 0.8));
	color = mix(color, streak_color, streak * streak_amount);

	// Foam wherever something solid is just below the surface (hull, later shores).
	float raw_depth = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw_depth, 1.0);
	float gap = VERTEX.z - behind.z / behind.w;
	float foam = 1.0 - smoothstep(0.4, 0.6, gap / foam_width + (n2 - 0.5) * 1.2);
	color = mix(color, foam_color, foam * 0.85);

	ALBEDO = color;
	ROUGHNESS = mix(0.32, 0.9, foam);
	SPECULAR = 0.2;
}

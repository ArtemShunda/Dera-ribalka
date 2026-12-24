shader_type spatial;

// Low-poly sea: waves move the vertices, and each triangle is shaded flat.

uniform vec3 deep_color : source_color = vec3(0.03, 0.2, 0.26);
uniform vec3 crest_color : source_color = vec3(0.2, 0.5, 0.52);
uniform float wave_height = 0.6;
uniform float wave_speed = 0.8;
// Random per-vertex movement that breaks up the regular grid.
uniform float choppiness = 0.35;

varying float height;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	vec2 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float t = TIME * wave_speed;
	float phase = hash(round(p * 10.0)) * TAU;
	height = sin(p.x * 0.35 + t) * 0.5
			+ sin(p.y * 0.45 - t * 1.2) * 0.3
			+ sin((p.x + p.y) * 0.8 + t * 1.7) * 0.2
			+ sin(phase + t * 1.5) * choppiness;
	VERTEX.y += height * wave_height;
}

void fragment() {
	// One normal per triangle gives the faceted look.
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = n * sign(dot(n, VIEW));
	ALBEDO = mix(deep_color, crest_color, smoothstep(-0.9, 1.1, height));
	ROUGHNESS = 0.7;
	SPECULAR = 0.2;
}

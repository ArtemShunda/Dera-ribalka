shader_type canvas_item;
// Turns flat shapes into something brushed: edges wander, and colours settle into strokes.

uniform sampler2D grain : repeat_enable, filter_linear;
uniform float wander = 5.0;
uniform float tint = 0.09;

vec3 paint(sampler2D picture, vec2 uv, vec2 pixel) {
	vec2 off = texture(grain, uv * 1.7).rg - 0.5;
	vec2 fine = texture(grain, uv * vec2(9.0, 6.0) + 0.37).rg - 0.5;
	vec3 color = texture(picture, uv + (off * 2.4 + fine) * wander * pixel).rgb;
	// Long, slanted strokes.
	vec2 along = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * uv;
	float stroke = texture(grain, along * vec2(3.0, 16.0)).r - 0.5;
	return color * (1.0 + stroke * 2.0 * tint);
}

void fragment() {
	// Of the four corners around a point, the calmest one gives the colour (a Kuwahara filter).
	vec3 best = vec3(0.0);
	float least = 1000.0;
	for (int corner = 0; corner < 4; corner++) {
		vec2 way = vec2(corner % 2 == 0 ? -1.0 : 1.0, corner < 2 ? -1.0 : 1.0);
		vec3 sum = vec3(0.0);
		vec3 squares = vec3(0.0);
		for (int x = 0; x < 4; x++) {
			for (int y = 0; y < 4; y++) {
				vec3 c = paint(TEXTURE, UV + way * vec2(float(x), float(y)) * TEXTURE_PIXEL_SIZE * 1.3, TEXTURE_PIXEL_SIZE);
				sum += c;
				squares += c * c;
			}
		}
		sum /= 16.0;
		vec3 spread = squares / 16.0 - sum * sum;
		float unrest = spread.r + spread.g + spread.b;
		if (unrest < least) {
			least = unrest;
			best = sum;
		}
	}
	COLOR = vec4(best, 1.0);
}

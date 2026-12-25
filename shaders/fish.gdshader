shader_type spatial;
// Fish of a school (see fish_schools.gd). Each one follows the school's loop with its own lead and
// distance from it, so the school bends where the way bends. The graphics card does all the moving.

// All lengths are in metres at sea size; ashore everything is "size" times larger.
uniform float size = 1.0;
uniform float swim_time = 0.0;
// Fish keep out of the way of the boat: its position, and how close they let it come.
uniform vec3 boat_position = vec3(0.0, -1000.0, 0.0);
uniform float boat_room = 8.0;
// How much deeper they swim in high waves.
uniform float dive = 0.0;

// Radius, two angles that shape the loop, and radians per second (below 0 the other way round).
instance uniform vec4 way = vec4(15.0, 0.0, 0.0, 0.1);
// Where on the loop the school starts, and how far down it can dive before it touches the ground.
instance uniform vec2 start_and_room = vec2(0.0);

// The same as FishSchools.way_at().
vec2 way_at(float turn) {
	return way.x * vec2(cos(turn) + 0.18 * cos(2.0 * turn + way.y), 0.75 * sin(turn) + 0.1 * sin(3.0 * turn + way.z));
}

void vertex() {
	// Along the way, to the side, upwards, and a random number.
	vec4 place = INSTANCE_CUSTOM;
	float own = place.w * TAU;
	float onward = sign(way.w);
	float turn = start_and_room.x + swim_time * way.w + onward * (place.x + 0.5 * sin(swim_time * 0.31 + own * 3.0)) / way.x;
	vec2 middle = way_at(turn);
	vec2 ahead = normalize(way_at(turn + onward * 0.03) - middle);
	vec2 spot = middle + vec2(-ahead.y, ahead.x) * (place.y + 0.35 * sin(swim_time * 0.5 + own));
	float height = place.z + 0.12 * sin(swim_time * 0.7 + own * 2.0);

	// The boat makes a hole in the school, which closes again behind it.
	vec2 away = NODE_POSITION_WORLD.xz / size + spot - boat_position.xz / size;
	float far = max(length(away), 0.01);
	float fear = clamp(1.0 - far / boat_room, 0.0, 1.0);
	away /= far;
	spot += away * boat_room * 0.5 * fear * fear;
	ahead = normalize(ahead + away * fear * 0.9);
	height -= min(dive + fear * 1.2, start_and_room.y);

	vec3 forward = vec3(ahead.x, 0.0, ahead.y);
	vec3 right = vec3(-ahead.y, 0.0, ahead.x);
	vec3 body = VERTEX * (0.8 + 0.4 * fract(place.w * 7.0));
	// The tail beats, the nose hardly moves. The nose is at -z.
	float wag = sin(swim_time * (7.0 + 5.0 * fear) + own * 5.0 - body.z * 4.0);
	body.x += wag * 0.22 * max(body.z + 0.1, 0.0);
	VERTEX = (vec3(spot.x, height, spot.y) + right * body.x + vec3(0.0, body.y, 0.0) - forward * body.z) * size;
	NORMAL = right * NORMAL.x + vec3(0.0, NORMAL.y, 0.0) - forward * NORMAL.z;
	COLOR.rgb *= 0.85 + 0.3 * fract(place.w * 13.0);
}

void fragment() {
	ALBEDO = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(0.04045, COLOR.rgb));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

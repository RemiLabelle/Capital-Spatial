shader_type spatial;
// Rock shared by all the asteroids: one colour, flat facets, and slow motion for MultiMesh rocks.
// MultiMesh setup: use_custom_data AND use_colors must both be on.
// Without use_colors, the Compatibility renderer shows random bright colours.
// Rocks that spin also float up and down. Rocks that do not spin (the front row, which has colliders) lean slowly instead.
// The alpha of each rock's colour is its room: the share of the bob or lean it may use without meeting a close
// neighbour (1 = all). tools/fit_rock_rooms.gd sets it: run it again after changing bob_metres or lean_degrees.
// Every motion makes a whole number of turns per hour: Godot restarts TIME every hour, and this hides the jump.

uniform vec3 tint : source_color = vec3(0.815, 0.745, 0.675); // colour of the rock
uniform vec3 shade_tint : source_color = vec3(0.170, 0.152, 0.262); // weak violet light on the side away from the sun
uniform float spin_strength : hint_range(0.0, 10.0) = 1.0; // 0 = no rock spins
uniform float lean_degrees : hint_range(0.0, 15.0) = 0.0; // how far the rocks that do not spin lean, one way then the other. Their colliders do not lean
uniform float bob_metres : hint_range(0.0, 3.0) = 0.0; // how far the spinning rocks float up and down. The belt widens their culling boxes by as much

// Matrix that turns a point around "axis" by "angle" (in radians).
mat3 turn_around(vec3 axis, float angle) {
	float c = cos(angle);
	float s = sin(angle);
	vec3 k = axis * (1.0 - c);
	return mat3(
		vec3(k.x * axis.x + c, k.x * axis.y + s * axis.z, k.x * axis.z - s * axis.y),
		vec3(k.y * axis.x - s * axis.z, k.y * axis.y + c, k.y * axis.z + s * axis.x),
		vec3(k.z * axis.x + s * axis.y, k.z * axis.y - s * axis.x, k.z * axis.z + c));
}

// How far something that turns about this many times per hour has turned now, in radians.
// Rounded to a whole number of turns per hour, so that it does not jump when TIME restarts.
float hourly_angle(float turns_per_hour, float time) {
	return fract(time / 3600.0 * round(turns_per_hour)) * TAU;
}

// A number from 0 to 1, different for each rock, that stays the same while the belt turns around Y:
// INSTANCE_ID repeats in every MultiMesh, so the height of the rock is mixed in.
float rock_number(int id, float height) {
	return fract(sin(float(id) * 12.9898 + height * 78.233) * 43758.5453);
}

void vertex() {
	// Custom data of each rock: x, y, z = spin axis stored as 0..1, w = speed in radians per second.
	// A normal MeshInstance3D has no custom data (all 0), so it does not move.
	// Which rocks spin comes from their data, never from spin_strength: at 0 they stop turning but still bob.
	float number = rock_number(INSTANCE_ID, MODEL_MATRIX[3].y);
	if (INSTANCE_CUSTOM.w != 0.0) {
		float speed = INSTANCE_CUSTOM.w * spin_strength;
		vec3 axis = normalize(INSTANCE_CUSTOM.xyz * 2.0 - 1.0 + vec3(0.0001));
		mat3 spin = turn_around(axis, hourly_angle(speed * 3600.0 / TAU, TIME));
		VERTEX = spin * VERTEX;
		NORMAL = spin * NORMAL;
		// Up and down once in 14 to 33 s. VERTEX is in the rock's own scaled space: turn "up" into it, and undo the scale.
		float lift = bob_metres * COLOR.a * sin(hourly_angle(mix(110.0, 260.0, number), TIME) + number * 40.0);
		VERTEX += transpose(mat3(MODEL_MATRIX)) * vec3(0.0, lift, 0.0) / dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz);
	} else if (INSTANCE_CUSTOM.y > 0.0) {
		// One way and back in 21 to 40 s, around a level axis that keeps its place on the belt.
		vec3 out_of_map = normalize(vec3(MODEL_MATRIX[3].x, 0.0, MODEL_MATRIX[3].z));
		vec3 along_belt = vec3(out_of_map.z, 0.0, -out_of_map.x);
		vec3 axis = normalize(transpose(mat3(MODEL_MATRIX)) * (out_of_map * cos(number * TAU) + along_belt * sin(number * TAU)));
		float lean = radians(lean_degrees) * COLOR.a * sin(hourly_angle(mix(90.0, 170.0, number), TIME) + number * 40.0);
		mat3 tilt = turn_around(axis, lean);
		VERTEX = tilt * VERTEX;
		NORMAL = tilt * NORMAL;
	}
}

void fragment() {
	ALBEDO = tint * COLOR.rgb; // COLOR = tone of each facet, painted in Blender ("FacetTone")
	ROUGHNESS = 0.95; // dry rock: almost no shine
	METALLIC = 0.0;
	SPECULAR = 0.2;
}

// How a light paints the rock. It replaces Godot's standard lighting for two reasons:
// half-lit facets turn a little warmer, and the side away from the sun is dark violet instead of flat black.
void light() {
	float facing = dot(NORMAL, LIGHT); // 1 = the facet looks at the light, -1 = it looks away
	vec3 lit = pow(vec3(max(facing, 0.0)), vec3(1.12, 1.25, 1.35)); // blue fades first, red last
	float away = LIGHT_IS_DIRECTIONAL ? max(-facing, 0.0) : 0.0; // only the sun gives violet shade, never a lamp
	DIFFUSE_LIGHT += (lit * ATTENUATION + shade_tint * away * away) * LIGHT_COLOR / PI;
}

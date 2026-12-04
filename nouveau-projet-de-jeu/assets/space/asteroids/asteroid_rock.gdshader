shader_type spatial;
// Rock shared by all the asteroids: one colour, flat facets, and a slow spin for MultiMesh rocks.
// MultiMesh setup: use_custom_data AND use_colors must both be on (colour = white).
// Without use_colors, the Compatibility renderer shows random bright colours.

uniform vec3 tint : source_color = vec3(0.815, 0.745, 0.675); // colour of the rock
uniform vec3 shade_tint : source_color = vec3(0.170, 0.152, 0.262); // weak violet light on the side away from the sun
uniform float spin_strength : hint_range(0.0, 10.0) = 1.0; // 0 = every rock stands still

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

void vertex() {
	// Custom data of each rock: x, y, z = spin axis stored as 0..1, w = speed in radians per second.
	// A normal MeshInstance3D has no custom data, so its speed is 0 and it does not move.
	float speed = INSTANCE_CUSTOM.w * spin_strength;
	if (speed != 0.0) {
		vec3 axis = normalize(INSTANCE_CUSTOM.xyz * 2.0 - 1.0 + vec3(0.0001));
		// Godot restarts TIME every hour. A whole number of turns per hour hides that jump.
		float turns_per_hour = round(speed * 3600.0 / TAU);
		mat3 spin = turn_around(axis, fract(TIME / 3600.0 * turns_per_hour) * TAU);
		VERTEX = spin * VERTEX;
		NORMAL = spin * NORMAL;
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

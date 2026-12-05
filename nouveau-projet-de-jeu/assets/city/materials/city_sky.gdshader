shader_type sky;
// Night sky of the city: the same haze as the fog, with slow clouds lit from below.

#include "city_light.gdshaderinc"

void sky() {
	vec3 air = haze_color(POSITION, EYEDIR);
	if (EYEDIR.y > 0.0) {
		float turn = TIME / 3600.0 * TAU; // Godot restarts TIME every hour. The clouds drift on a circle that closes in one hour, and this hides the jump.
		vec2 p = EYEDIR.xz / (EYEDIR.y + 0.15) * 1.6 + 3.2 * vec2(1.0 - cos(turn), sin(turn));
		float cloud = noise(p) * 0.55 + noise(p * 2.3 + 7.0) * 0.30 + noise(p * 5.1) * 0.15;
		air *= mix(1.0, 0.72 + 0.75 * smoothstep(0.35, 0.8, cloud), smoothstep(0.0, 0.22, EYEDIR.y));
	}
	COLOR = air;
}

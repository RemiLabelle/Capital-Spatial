// The three storms of Adam: where they are, how they move and when they flash.
// All the shaders of Adam read these numbers here.
// STORM, STORM_START, STORM_SWEEP and STORM_HEIGHT describe the clouds as they are modelled in blender/adam.blend ("Dust" and "Lightning").
// If you change them here only, the shadows and the light no longer fit the clouds.
// The ..._PER_HOUR numbers can be changed freely. Use whole numbers: Godot restarts TIME every hour, and this hides the jump.

const vec4 STORM[3] = { // where the eye is at the start (direction from the centre of the planet), and the size: half the width in metres
	vec4(0.9649, 0.2250, 0.1356, 9.0),
	vec4(-0.8172, 0.2250, 0.5307, 9.0),
	vec4(-0.3726, 0.1045, -0.9221, 5.6)
}; // they follow each other at 101 to 139 degrees, so there is nearly always a storm on the side that the player sees
const float STORM_START[3] = { 0.4, 1.5, 2.6 }; // how far each spiral is turned at the start, in radians
const float STORM_SWEEP = 2.5; // how tightly the arms are wound
const float STORM_HEIGHT = 39.9; // distance from the centre of the planet
const float TRAVELS_PER_HOUR = 15.0; // around the planet, to the east
const float SPINS_PER_HOUR = 60.0; // around their own eye
const float BURSTS_PER_HOUR = 600.0; // how often a storm flashes: every 6 s

const vec3 POLE = vec3(0.0, 1.0, 0.0);

// Turns p around an axis of length 1 by an angle in radians (Rodrigues' formula). Same job as turn_around in asteroid_rock.gdshader, without a matrix.
vec3 turn_around(vec3 p, vec3 axis, float angle) {
	return p * cos(angle) + cross(axis, p) * sin(angle) + axis * dot(axis, p) * (1.0 - cos(angle));
}

// How far something has turned now, in radians
float hour_angle(float per_hour, float time) {
	return fract(time / 3600.0 * per_hour) * TAU;
}

// The storms travel around the planet. Turn a point of the planet back by the same angle, and for that point the storms stand still.
vec3 seen_from_storms(vec3 p, float time) {
	return turn_around(p, POLE, -hour_angle(TRAVELS_PER_HOUR, time));
}

// A burst is four strikes of lightning, number 0 to 3. How bright is this one now? 1 = it has just struck, then it fades away.
float strike(int storm, int number, float time) {
	float burst = time / 3600.0 * BURSTS_PER_HOUR + float((storm + 2) % 3) / 3.0; // the storms take turns
	float random = fract(sin(mod(floor(burst), BURSTS_PER_HOUR) * 12.9898 + float(storm * 4 + number) * 78.233) * 43758.5453);
	float age = fract(burst) * 3600.0 / BURSTS_PER_HOUR - 0.1 - float(number) * (0.5 + 0.35 * random); // in seconds
	return smoothstep(0.0, 0.07, age) * exp(-1.4 * max(age, 0.0));
}

// How bright the heart of a storm is now: always a weak glow, and its strikes on top of it (up to about 1.4)
float storm_flash(int storm, float time) {
	float strikes = 0.0;
	for (int number = 0; number < 4; number++) {
		strikes += strike(storm, number, time);
	}
	return 0.4 + min(strikes, 1.1);
}

// Shared by the re-entry plasma's shaders: its colours, its heat, its two clocks and its noise. Each PlasmaPart sets
// these from its EntryPlasma (PlasmaPart.SetShared). Both clocks are the timeline's position, never the wall clock,
// so a seek lands on the same picture: fx_time is in seconds times the look's flicker speed (the flow, the flicker),
// fx_seconds in real seconds (what keeps real time whatever the flicker speed).

uniform vec3 core_color : source_color = vec3(1.0, 0.97, 0.86); // white-hot: only the top tenth of the ramp
uniform vec3 mid_color : source_color = vec3(1.0, 0.62, 0.16); // the fire's own colour: the ramp tops out at it
uniform vec3 edge_color : source_color = vec3(0.95, 0.18, 0.22); // at the thin edges, where it is coolest
uniform vec3 tail_color : source_color = vec3(0.62, 0.80, 1.0); // in the long wake
uniform float heat : hint_range(0.0, 1.0) = 0.0;
uniform float fx_time = 0.0; // the timeline's seconds times the look's flicker speed
uniform float fx_seconds = 0.0; // the timeline's seconds
uniform float noise_scale = 1.0; // more = finer streaks
uniform float brightness = 1.0;

// A number from 0 to 1 for a cell of whole numbers. Made of whole-number steps only, so every graphics card draws the
// same plasma. A negative coordinate wraps to a large uint, which hashes as well.
float plasma_hash(ivec2 cell) {
	uint x = uint(cell.x) + 2654435769u * (uint(cell.y) + 1u);
	x ^= x >> 16u;
	x *= 0x7feb352du;
	x ^= x >> 15u;
	x *= 0x846ca68bu;
	x ^= x >> 16u;
	return float(x >> 8u) / 16777216.0;
}

// Value noise: one random value per cell of whole numbers, blended smoothly between them.
float plasma_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	vec2 u = f * f * (3.0 - 2.0 * f);
	ivec2 c = ivec2(i);
	return mix(mix(plasma_hash(c), plasma_hash(c + ivec2(1, 0)), u.x),
		mix(plasma_hash(c + ivec2(0, 1)), plasma_hash(c + ivec2(1, 1)), u.x), u.y);
}

// The noise wrapped around the effect: p.x is in turns (0 to 1 around it) and `around` cells make one turn, so there
// is no seam. The count is whole: every caller passes int(round(k * noise_scale)), since a count with a fraction
// would leave a seam where the turn closes.
float plasma_noise_wrapped(vec2 p, int around) {
	int cells = max(around, 1);
	vec2 q = vec2(fract(p.x) * float(cells), p.y); // fract: never negative, so no negative int reaches %
	vec2 i = floor(q);
	vec2 f = q - i;
	vec2 u = f * f * (3.0 - 2.0 * f);
	int x0 = int(i.x) % cells; // i.x reaches cells itself when fract(p.x) * cells rounds up
	int x1 = (int(i.x) + 1) % cells;
	int y = int(i.y);
	return mix(mix(plasma_hash(ivec2(x0, y)), plasma_hash(ivec2(x1, y)), u.x),
		mix(plasma_hash(ivec2(x0, y + 1)), plasma_hash(ivec2(x1, y + 1)), u.x), u.y);
}

// Four octaves of the wrapped noise. Each is twice as fine along and around: its turn stays one turn of twice the
// cells.
float plasma_fbm_wrapped(vec2 p, int around) {
	float sum = 0.0;
	float amp = 0.55;
	for (int o = 0; o < 4; o++) {
		sum += amp * plasma_noise_wrapped(p, around);
		p.y *= 2.0;
		around *= 2;
		amp *= 0.5;
	}
	return sum;
}

float plasma_fbm(vec2 p) {
	float sum = 0.0;
	float amp = 0.55;
	for (int o = 0; o < 4; o++) {
		sum += amp * plasma_noise(p);
		p = p * 2.03 + vec2(17.0, 9.0);
		amp *= 0.5;
	}
	return sum;
}

// How hot -> what colour: 0 = the edge colour, rising to the mid colour at 0.5, which it keeps up to 0.9; only the top
// tenth turns to the core colour, so the fire stays saturated and white is left to a small tip.
vec3 plasma_ramp(float x) {
	vec3 c = mix(edge_color, mid_color, smoothstep(0.05, 0.5, x));
	return mix(c, core_color, smoothstep(0.9, 1.0, x));
}

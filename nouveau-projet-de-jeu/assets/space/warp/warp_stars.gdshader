shader_type canvas_item;
// The stars of the time warp. Each instance of a unit quad is one star, stretched into a streak
// from where it is to where it was 0.05 s ago. A star sweeps from far to near over star_span of
// travel, then comes back far away with a fresh layout: a new spot, wall angle and brightness.
// The stars only add light: their alpha 0 leaves the backdrop's opacity as the picture's alpha.
render_mode blend_premul_alpha, unshaded;

#include "warp_space.gdshaderinc"

uniform float speed; // towards the eye, in depth per second
uniform float spin_angle; // how far the tube has turned, 0 to TAU
uniform float spin_rate; // in radians per second
uniform float pixel; // one pixel, in H
uniform float star_span;
uniform int layouts;

// Scales the light of the stars in the formed tube, so that the white core of the travel is as wide
// as the preview's 0.205 H: 1.0 gives 0.2090 H and 0.97 gives 0.2051 H. The test that measures it,
// test_the_travel_core_is_as_white_as_the_preview, holds the core to 0.205 ± 0.006 H, which any gain
// from about 0.945 to 1.01 meets: it pins the look, not this value.
const float CORE_GAIN = 0.97;
// The deepest a star or its tail goes, a little past where stars come back (NEAR + star_span): a
// star brightens over its first 1.6 of depth from here.
const float DEEPEST = FAR + 0.6;
const vec3 BANDS[3] = vec3[3](vec3(47.0, 224.0, 200.0) / 255.0, vec3(79.0, 134.0, 255.0) / 255.0,
		vec3(165.0, 101.0, 255.0) / 255.0); // teal, blue and violet, one for each third of the wall
const vec3 CORE = vec3(238.0, 244.0, 255.0) / 255.0;

varying vec4 streak; // in quad widths: the length, the glow's width and the core's width; then the core's alpha
varying vec3 glow_colour;

uint mix_bits(uint x) {
	x ^= x >> 16u;
	x *= 2146121005u;
	x ^= x >> 15u;
	x *= 2221713035u;
	x ^= x >> 16u;
	return x;
}

// A number from 0 to 1 that depends only on the star, its layout and what it is for (salt).
float random(uint star, uint layout, uint salt) {
	return float(mix_bits(star * 2654435769u ^ mix_bits(layout * 8u + salt))) / 4294967295.0;
}

vec2 dir(float angle) {
	return vec2(cos(angle), sin(angle));
}

// Where a star at depth z shows: loose in space at free_at without the tube, on its wall at angle
// with it, and following the far end's sway more the farther it is.
vec2 on_screen(vec2 free_at, float angle, float z) {
	return mix(free_at, WALL * dir(angle), tunnel) / z * FOCAL + sway * sway_share(z);
}

void vertex() {
	// The editor runs no script, so there every uniform is 0: these floors keep x % 0u and x / 0.0
	// out of the maths. WarpTunnel sends a span far deeper than NEAR and many layouts, which they
	// leave as they are.
	float span = max(star_span, NEAR);
	uint id = uint(INSTANCE_ID);
	float along = travelled + random(id, 0u, 0u) * span;
	uint layout = uint(floor(along / span)) % uint(max(layouts, 1)); // along is never negative
	float z = NEAR + span - mod(along, span);
	vec2 free_at = (0.04 + sqrt(random(id, layout, 2u)) * 2.2) * dir(random(id, layout, 1u) * TAU);
	float angle = random(id, layout, 3u) * TAU;
	float bright = 0.35 + 0.65 * random(id, layout, 4u);

	vec2 head = on_screen(free_at, angle + spin_angle, z);
	vec2 tail = on_screen(free_at, angle + spin_angle - spin_rate * 0.1, min(z + speed * 0.05, DEEPEST));
	float lum = bright * clamp((DEEPEST - z) / 1.6, 0.0, 1.0) * (0.5 + 0.5 * clamp((FAR - z) / FAR, 0.0, 1.0));
	float level = mix(1.0 / 3.0, 1.0, lum);
	float shown = clamp((NEAR + span - z) / 0.3, 0.0, 1.0) * clamp((z - NEAR) / 0.05, 0.0, 1.0);
	float core_gain = mix(1.0, CORE_GAIN, tunnel);

	float weight = 0.6 + level; // brighter stars draw wider lines
	float thinnest = 0.6 * pixel; // no line is drawn thinner than 0.6 px
	float glow_width = max((2.0 + 2.4 * tunnel) * weight * UNIT, thinnest);
	float core_width = max(0.9 * weight * UNIT, thinnest);
	float quad = glow_width + 2.0 * pixel; // a pixel to spare on each side for the antialiasing
	vec2 stretch = tail - head;
	float len = length(stretch);
	vec2 forward = len > 1e-6 ? stretch / len : vec2(1.0, 0.0);
	VERTEX = (head + tail) * 0.5 + forward * (len + quad) * VERTEX.x + vec2(-forward.y, forward.x) * quad * VERTEX.y;

	uint band = min(uint(angle / TAU * 3.0), 2u);
	glow_colour = BANDS[band] * (0.1 + 0.6 * tunnel) * level * shown * core_gain;
	streak = vec4(len / quad, glow_width / quad, core_width / quad, (0.3 + 0.6 * level) * shown * core_gain);
}

// A capsule around the streak, in quad widths, antialiased over a pixel: the band's glow with a
// whiter core inside it.
void fragment() {
	vec2 p = (UV - 0.5) * vec2(streak.x + 1.0, 1.0);
	float from_line = length(vec2(max(abs(p.x) - streak.x * 0.5, 0.0), p.y));
	float aa = max(fwidth(from_line), 1e-5);
	float glow = clamp((streak.y * 0.5 - from_line) / aa + 0.5, 0.0, 1.0);
	float core = clamp((streak.z * 0.5 - from_line) / aa + 0.5, 0.0, 1.0);
	COLOR = vec4(glow_colour * glow + CORE * streak.w * core, 0.0);
}

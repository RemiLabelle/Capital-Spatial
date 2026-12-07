shader_type spatial;
render_mode unshaded;
// The sandstorm's wall of sand, as the preview draws it (SAND[0], its lines 374-375): the 54 instances of the storm's
// BillowField, each one billow of the table Sandstorm sends, wall_a = (angle, radius, height, size) and
// wall_b = (phase, across, delay, shade), billow i in layer i % 3. Through the warning each billow rolls in from a line
// 82 m upwind (the root's −X), 4 m further back a layer up, spread across the wind, to its place on a ring round the
// zone, which turns; it starts higher and settles to its own height, bobs, pulses, and turns about itself. It grows in
// over 2.5 s from its delay and shrinks to nothing in place over the dissipation. Two fixes to the preview: its size is
// also times smoothstep(0, 1, t), so that no billow pops in at Play() part grown, and times Presence, so that none is
// left at Gone. Its colour runs from #cf9654 to #e9c98a by its shade, lit by billow.gdshaderinc with 0.6 of it shining
// whatever the light. A billow as small as the preview's cut-off, or past the table, is not drawn.

#include "res://assets/climate/common/climate_place.gdshaderinc"
#include "res://assets/climate/common/billow.gdshaderinc"

const uint BILLOWS = 54u; // the table's, which the field lays
const int CLEARING = 2; // Clearing's channel in the curve table's row 0
const int PRESENCE = 3; // Presence's
const vec3 SAND_DARK = vec3(0.811765, 0.588235, 0.329412); // #cf9654
const vec3 SAND_LIGHT = vec3(0.913725, 0.788235, 0.541176); // #e9c98a
const float EMISSIVE = 0.6; // of its colour a billow shines whatever the light
const float START_X = -82.0; // m along x: the bottom layer's line at Play()
const float LAYER_BACK = 4.0; // m further back each layer up
const float START_RISE = 1.25; // a billow starts this many times its own height up
const float RING_TURN = 0.1; // rad/s
const float BOB = 0.5; // m
const float BOB_RATE = 1.3; // rad/s
const float PULSE = 0.1; // of its size
const float PULSE_RATE = 1.9; // rad/s
const float SPIN = 0.25; // rad/s about its own y
const float GROW = 2.5; // s, from its delay
const float SHOWN = 0.02; // m: a billow this small or smaller is not drawn, as in the preview

uniform vec4 wall_a[54]; // each billow's turn round the zone (rad), its radius there (m), its height (m) and size (m)
uniform vec4 wall_b[54]; // its phase (rad), where across the wind it starts (m), its delay (s) and its shade

varying flat vec3 sand;

// The preview's sm(from, to, x): a smoothstep whose edges are the table's and the run's. They may be equal, as the
// editor's zeros make them, so the span has a floor; swapped, it runs the other way, as GLSL's and the preview's do.
float eased(float from, float to, float x) {
	float span = to - from;
	float share = clamp((x - from) / (abs(span) < 1e-4 ? 1e-4 : span), 0.0, 1.0);
	return share * share * (3.0 - 2.0 * share);
}

void vertex() {
	uint id = uint(INSTANCE_ID);
	uint at = min(id, BILLOWS - 1u);
	vec4 placed = wall_a[at];
	vec4 looks = wall_b[at];
	float t = run_time;
	float layer = float(id % 3u);
	float phase = looks.x;
	float delay = looks.z;
	float closed = eased(delay, phase_times.x, t); // 0 on its start line, 1 on the ring
	float turn = placed.x + t * RING_TURN;
	vec2 start = vec2(START_X - layer * LAYER_BACK, looks.y);
	vec2 ring = vec2(cos(turn), sin(turn)) * placed.y;
	vec2 xz = mix(start, ring, closed);
	float y = mix(placed.z * START_RISE, placed.z, closed) + sin(t * BOB_RATE + phase) * BOB;
	float size = placed.w * smoothstep(0.0, GROW, t + delay) * (1.0 + PULSE * sin(t * PULSE_RATE + phase))
		* (1.0 - smoothstep(0.0, 1.0, curve(0, CLEARING, t))) * smoothstep(0.0, 1.0, t) * curve(0, PRESENCE, t);
	if (id >= BILLOWS || size <= SHOWN) {
		size = 0.0; // every corner on the centre: nothing to draw
	}
	float yaw = t * SPIN + phase;
	VERTEX = billow_vertex(VERTEX, vec3(xz.x, y, xz.y), size, 1.0, yaw);
	billow_normal = billow_normal_of(NORMAL, 1.0, yaw);
	sand = mix(SAND_DARK, SAND_LIGHT, looks.w);
}

void fragment() {
	ALBEDO = billow_colour(sand, COLOR.rgb, billow_normal, EMISSIVE);
}

shader_type spatial;
render_mode unshaded;
// The cyclone's deck of rainbands, as the preview draws it (CYC[1], its DECK table): the 64 instances of the cyclone's
// BillowField, each one cloud of the table Cyclone sends, deck_a = (angle, radius, height offset, size) and
// deck_b = (s, flattening, shade, phase). Three spiral arms turn round the eye at 0.55 rad/s inside to 0.385 rad/s
// outside, toward decreasing angle; through the warning the deck draws in from 1.7 times its radius and lowers from 34 to
// 24 m, the inner clouds appearing first (all by 6 s); dissipating it spreads to 1.6 times, rises 8 m and shrinks to 40%,
// then to nothing over the last second (Presence). Every motion is a closed form of run_time.

#include "res://assets/climate/common/climate_place.gdshaderinc"
#include "res://assets/climate/common/billow.gdshaderinc"

const uint CLOUDS = 64u;
const int CLEARING = 2;
const int PRESENCE = 3;
const vec3 SLATE = vec3(0.541176, 0.588235, 0.635294); // #8a96a2
const vec3 SLATE_DARK = vec3(0.396078, 0.443137, 0.490196); // #65717d
const float EMISSIVE = 0.3;
const float TURN = 0.55; // rad/s at the eye, 30% slower at the rim
const float SHOWN = 0.02;

uniform vec4 deck_a[64];
uniform vec4 deck_b[64];

varying flat vec3 cloud;

float eased(float from, float to, float x) {
	float share = clamp((x - from) / max(to - from, 1e-4), 0.0, 1.0);
	return share * share * (3.0 - 2.0 * share);
}

void vertex() {
	uint id = uint(INSTANCE_ID);
	uint at = min(id, CLOUDS - 1u);
	vec4 placed = deck_a[at];
	vec4 looks = deck_b[at];
	float t = run_time;
	float warning = phase_times.x;
	float gather = eased(0.0, warning, t);
	float clearing = curve(0, CLEARING, t);
	float wide = 1.0 + 0.7 * (1.0 - gather) + clearing * 0.6;
	float s = looks.x;
	float ang = placed.x - t * TURN * (1.0 - 0.3 * s);
	float rad = placed.y * wide;
	float y = mix(34.0, 24.0, gather) + clearing * 8.0 + placed.z + sin(t * 0.7 + float(id)) * 0.4;
	float size = placed.w * eased(0.0, 3.0, t - s * 3.0) * (1.0 - clearing * 0.6) * curve(0, PRESENCE, t);
	if (id >= CLOUDS || size <= SHOWN) {
		size = 0.0;
	}
	float yaw = float(id) * 1.3;
	VERTEX = billow_vertex(VERTEX, vec3(cos(ang) * rad, y, sin(ang) * rad), size, looks.y, yaw);
	billow_normal = billow_normal_of(NORMAL, looks.y, yaw);
	cloud = mix(SLATE, SLATE_DARK, looks.z);
}

void fragment() {
	ALBEDO = billow_colour(cloud, COLOR.rgb, billow_normal, EMISSIVE);
}

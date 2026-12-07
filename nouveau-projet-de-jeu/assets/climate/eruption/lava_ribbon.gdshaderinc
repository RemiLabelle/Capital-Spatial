// The eruption's lava ribbons (the river and the fissures; ERUPT[2], its lines 472-482 and 489-496): flat strips LavaRibbon
// builds once at Play() along the paths of LavaPaths, a point of the path each pair of vertices: NORMAL is the unit way
// across the strip (y = 0), UV.x the share of the path's length, UV.y the side, -1 or 1. The shader moves each vertex
// out by the strip's half width, grows the strip along its length, glows it, cools it and fades it, all from run_time.
#ifndef ERUPTION_LAVA_RIBBON
#define ERUPTION_LAVA_RIBBON

#include "res://assets/climate/common/climate_place.gdshaderinc"

const int LAVA_BUILD = 0; // channels of the curve table's row 0
const int LAVA_STRENGTH = 1;
const int LAVA_PRESENCE = 3;
const vec3 LAVA = vec3(1.0, 0.541176, 0.121569); // #ff8a1f
const vec3 LAVA_HIGH = vec3(1.0, 0.788235, 0.290196); // #ffc94a
const vec3 LAVA_CRUST = vec3(0.227451, 0.164706, 0.133333); // #3a2a22
const float RIVER_GROWS_FROM = 0.5; // s: the river's head leaves the crater
const float COOLING = 2.0; // s of the dissipation the lava takes to cool to crust

uniform int kind; // 0 the river, 1 the fissures

// The share of the path's length that is open at run time t: the river grows from t = 0.5 s and reaches the zone about
// W + 1; a fissure opens from 12 % to 62 % over the warning and fully over the first 3 s of the event.
float lava_reveal(float t) {
	float w = max(phase_times.x, 1e-3);
	if (kind == 0) {
		return smoothstep(RIVER_GROWS_FROM, w + 1.0, t);
	}
	return mix(0.12 + 0.5 * clamp(t / w, 0.0, 1.0), mix(0.62, 1.0, smoothstep(w, w + 3.0, t)), step(w, t));
}

// 1 while hot, 0 once crusted: it cools over the first COOLING seconds of the dissipation.
float lava_hot(float t) {
	float start = phase_times.x + phase_times.y;
	return 1.0 - clamp((t - start) / min(COOLING, max(phase_times.z, 1e-3)), 0.0, 1.0);
}

float lava_pulse(float t) {
	return 0.75 + 0.25 * sin(t * 5.0);
}

// The strip's half width in metres: core, then glow.
float lava_core_half(float t) {
	return kind == 0 ? 0.55 : 0.16 + 0.2 * curve(0, LAVA_STRENGTH, t);
}

float lava_glow_half(float t) {
	return kind == 0 ? 1.8 : 1.1;
}

#endif

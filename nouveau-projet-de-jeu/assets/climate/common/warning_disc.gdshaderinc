// Where the warning disc lies and how much it shows (warning_disc.gdshader), as the preview lays it (its lines 304-308)
// and fades it (its lines 600-601). It lies DISC_LIFT above the ground under it or the sea's level, whichever is
// higher, so that it follows the beach and the dunes and does not move with the water.
// It is shared with the tests' probes (tests/climate_disc_probe.gdshader, tests/climate_disc_alpha_probe.gdshader),
// which check it against the place's reading and against the preview's alphas.
#ifndef CLIMATE_WARNING_DISC
#define CLIMATE_WARNING_DISC

#include "res://assets/climate/common/climate_place.gdshaderinc"

const float DISC_LIFT = 0.13; // m
const int DISC_CLEARING = 2; // Clearing's channel in the curve table's row 0
const float DISC_FADED = 0.005; // a fill this faint is not drawn, nor is the rim

// The disc's height over a point of the event frame's x/z plane, in metres above the root.
float disc_height(vec2 event_xz) {
	return max(ground_at(event_xz), sea_level) + DISC_LIFT;
}

// The disc's alpha at run time t, on its fill (rim 0) or its rim (rim 1, WarningDisc's vertex colour alpha). Through
// the warning the fill pulses at 0.25 ± 0.08 and the rim shows at 0.9; from 0.3 s before the event they settle, over
// 1.5 s, to 0.07 and 0.38. Both fade in over the first 0.4 s and out with Clearing, and as in the preview neither is
// drawn, 0, once the fill is DISC_FADED or less.
float disc_alpha(float t, float rim) {
	float settled = smoothstep(phase_times.x - 0.3, phase_times.x + 1.2, t);
	float shown = (1.0 - curve(0, DISC_CLEARING, t)) * smoothstep(0.0, 0.4, t);
	float fill = mix(0.25 + 0.08 * sin(5.0 * t), 0.07, settled) * shown;
	return fill > DISC_FADED ? mix(fill, mix(0.9, 0.38, settled) * shown, rim) : 0.0;
}

#endif

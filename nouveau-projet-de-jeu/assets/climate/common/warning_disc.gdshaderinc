// Where the warning disc lies (warning_disc.gdshader), as the preview lays it: DISC_LIFT above the ground under it or
// the sea's level, whichever is higher, so that it follows the beach and the dunes and does not move with the water.
// It is shared with the tests' probe (tests/climate_disc_probe.gdshader), which checks it against the place's reading.
#ifndef CLIMATE_WARNING_DISC
#define CLIMATE_WARNING_DISC

#include "res://assets/climate/common/climate_place.gdshaderinc"

const float DISC_LIFT = 0.13; // m

// The disc's height over a point of the event frame's x/z plane, in metres above the root.
float disc_height(vec2 event_xz) {
	return max(ground_at(event_xz), sea_level) + DISC_LIFT;
}

#endif

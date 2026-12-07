// The slots of a sprite field: each instance is one slot, reborn every `life` seconds, and each birth is a cycle that
// lives or not. Which slots are alive is a function of the run time alone, so any moment of a run is drawn as it would
// be had every frame before it been drawn. A shader includes this before it declares anything this file's functions
// take as an argument (life, slots, ...): Godot refuses an argument that a global of the same name precedes.
#ifndef CLIMATE_SLOTS
#define CLIMATE_SLOTS

#include "res://assets/climate/common/climate_hash.gdshaderinc"
#include "res://assets/climate/common/climate_place.gdshaderinc"

// Whether slot `id` of a field of `slots` slots, each living `life` seconds, is alive at run_time; and its cycle, its
// age and the run time of its birth. Slot i is first born at oᵢ = (i + random(i, 0, 0)) / slots × life, then every
// life: from oᵢ on its cycle is k = floor((t − oᵢ) / life). It lives that cycle when random(i, k, 1) is below the
// rate curve (`rate_channel` of `rate_row`) at its birth times accept_scale, so that births per second are the curve
// times accept_scale × slots / life: the emitter's rate (Emitter.AcceptScale).
bool slot_alive(uint id, float life, float slots, float accept_scale, int rate_row, int rate_channel,
		out uint cycle, out float age, out float birth) {
	float span = max(life, 1e-3);
	float offset = (float(id) + climate_random(id, 0u, 0u)) / max(slots, 1.0) * span;
	cycle = 0u;
	birth = offset;
	age = run_time - offset;
	if (age < 0.0) {
		return false; // never born yet
	}
	cycle = uint(floor(age / span));
	birth = offset + float(cycle) * span;
	age = run_time - birth;
	return climate_random(id, cycle, 1u) < curve(rate_row, rate_channel, birth) * accept_scale;
}

#endif

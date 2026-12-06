// The climate effects' random numbers: stateless, from whole numbers only, so that every driver draws the same and a
// moment of a run can be drawn without the ones before it. Every random value of one life of a slot is
// climate_random(slot, cycle, salt), one salt per value.
#ifndef CLIMATE_HASH
#define CLIMATE_HASH

// Chris Wellons' lowbias32: every bit of x moves about half the bits of the result. uint products wrap modulo 2^32.
uint climate_bits(uint x) {
	x ^= x >> 16u;
	x *= 0x7feb352du;
	x ^= x >> 15u;
	x *= 0x846ca68bu;
	x ^= x >> 16u;
	return x;
}

// A random number in [0, 1) for (id, cycle, salt): the hash's top 24 bits, which a float holds exactly.
float climate_random(uint id, uint cycle, uint salt) {
	return float(climate_bits(id ^ climate_bits(cycle ^ climate_bits(salt ^ 0x9e3779b9u))) >> 8u) / 16777216.0;
}

#endif

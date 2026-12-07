// The tidal wave's water height, the preview's (its lines 328 and 405-409), in the shore frame of
// climate_place.gdshaderinc: +X out to sea from the waterline, which the zone's centre stands on. TidalWave sends its
// curves each frame of the run. The water patch lifts its grid by it; the spray and the splashes land on it.
// Over the last WATER_EDGE metres inside the patch's box every term and the foam fade to nothing, so that the patch is
// flat, plain sea where the sea's cut meets it. The editor sends zeros: then the box is empty and nothing moves.
#ifndef CLIMATE_WATER
#define CLIMATE_WATER

#include "res://assets/climate/common/climate_place.gdshaderinc"

uniform float build; // the run's Build: the ripples' share
uniform float draw_back; // m the sea draws back off the beach (TidalWaveLook.DrawBack)
uniform float crest_along; // m out to sea the crest stands (TidalWaveLook.CrestAlong)
uniform float crest_height; // m the crest stands above the sea (TidalWaveLook.CrestHeight)
uniform float flood_rise; // the flood's share, from 0 to 1 (TidalWaveLook.FloodRise)

const float WATER_EDGE = 10.0; // m inside the patch's box over which the water fades flat
const float FLOOD_LEVEL = 2.5; // m above the sea
const float FLOOD_SLOSH = 0.22; // m either way

// 1 inside the patch's box, falling to 0 over its last WATER_EDGE metres; 0 outside it.
float water_edge_fade(vec2 shore_xz) {
	vec2 far_corner = patch_box.xy + vec2(patch_box.w, patch_rows) * patch_box.z;
	vec2 inside = min(shore_xz - patch_box.xy, far_corner - shore_xz);
	return smoothstep(0.0, WATER_EDGE, min(inside.x, inside.y));
}

// The water's height above the sea at a point of the shore frame, in metres, and the share of it that is white foam:
// the ripples (as Build grows), less the draw-back, plus the crest, then the flood where it stands higher. Its terms'
// anchors are the preview's: the draw-back and the crest on the waterline, the flood on the zone's centre.
float water_height(vec2 shore_xz, out float foam) {
	float x = shore_xz.x;
	float z = shore_xz.y;
	float t = run_time;
	float ripples = 0.11 * sin(0.6 * x + 1.6 * t) * cos(0.5 * z - 1.2 * t) + 0.05 * sin(1.7 * x - 2.3 * t + z);
	float height = ripples * build - draw_back * (1.0 - smoothstep(7.0, 43.0, x)) * exp(-z * z / 480.0);
	// The crest: an asymmetric Gaussian, steep on its landward face. White on its band, a lighter foam on its back.
	float dx = x - crest_along;
	float profile = exp(-dx * dx / (dx < 0.0 ? 14.0 : 80.0)) * exp(-z * z / 420.0);
	height += crest_height * profile;
	foam = 0.0;
	if (profile > 0.6 && dx < 1.5 && crest_height > 1.0) {
		foam = 1.0;
	} else if (dx > 0.0 && dx < 14.0 && crest_height > 1.5) {
		foam = 0.35 * profile;
	}
	// The flood: a sloshing level over the zone, foaming as it moves.
	float flood = (FLOOD_LEVEL + FLOOD_SLOSH * sin(2.2 * t + 0.4 * x + 0.3 * z)) * flood_rise
		* (1.0 - smoothstep(11.5, 16.0, length(shore_xz)));
	if (flood > 0.0 && flood > height) { // no flood, no maximum: the draw-back and the ripples keep their troughs, and no foam
		height = flood;
		foam = max(foam, 0.25 + 0.3 * sin(0.9 * x + 3.0 * t) * sin(0.8 * z - 2.0 * t));
	}
	float fade = water_edge_fade(shore_xz);
	foam *= fade;
	return height * fade;
}

#endif

shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled;
// The eruption's ash blanket (ERUPT[1], its line 470): AshBlanket's 15 m disc, laid on the ground 0.04 m up, ash grey
// (#8c857e) fading in to alpha 0.42 from t = W to W + 0.7 of the active phase (10 to 24 s), thinned to 0.6 of that by
// Clearing and gone with Presence. It draws at priority 1, under the warning disc and the lava, so that the fissures
// show through it.

#include "res://assets/climate/common/warning_disc.gdshaderinc"
#include "res://assets/climate/common/climate_light.gdshaderinc"

const vec3 ASH_BLANKET = vec3(0.549020, 0.521569, 0.494118); // #8c857e
const float BLANKET_ALPHA = 0.42;
const float BLANKET_LIFT = 0.04; // m above the ground
const float SHOWN = 0.004;

varying flat float shown_alpha;

void vertex() {
	VERTEX.y = max(ground_at(VERTEX.xz), sea_level) + BLANKET_LIFT;
	// The span has a floor: smoothstep is undefined with equal edges, as the editor's zeros make them.
	float built = smoothstep(phase_times.x, phase_times.x + max(0.7 * phase_times.y, 1e-3), run_time);
	shown_alpha = BLANKET_ALPHA * built * (1.0 - 0.6 * curve(0, 2, run_time)) * curve(0, 3, run_time);
}

void fragment() {
	if (shown_alpha <= SHOWN) {
		discard;
	}
	ALBEDO = climate_lit(ASH_BLANKET, vec3(0.0, 1.0, 0.0), 0.4);
	ALPHA = shown_alpha;
}

shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
// The cyclone's shaft of light in the eye (the preview's SG strip: #fff4c8, 6.8 m wide, alpha 0.16 x Strength), an
// open unit cylinder of radius 3.4 m stretched up to half the deck's height. Closed form of run_time; Presence takes it
// away at Gone, and smoothstep(0, 1, t) keeps it dark at Play() and with the zeros the editor sends.

#include "res://assets/climate/common/climate_place.gdshaderinc"

const int STRENGTH = 1;
const int CLEARING = 2;
const int PRESENCE = 3;
const vec3 BEAM =vec3(1.0, 0.956863, 0.784314); // #fff4c8
const float PEAK = 0.16;

varying float shaft_alpha;

void vertex() {
	float t = run_time;
	float share = clamp(t / max(phase_times.x, 1e-4), 0.0, 1.0);
	share = share * share * (3.0 - 2.0 * share);
	float top = mix(34.0, 24.0, share) + curve(0, CLEARING, t) * 8.0;
	// the mesh is 1 m tall, centred: from the ground up to the deck
	VERTEX = vec3(VERTEX.x, (VERTEX.y + 0.5) * top, VERTEX.z);
	shaft_alpha = PEAK * curve(0, STRENGTH, t) * curve(0, PRESENCE, t) * smoothstep(0.0, 1.0, t);
}

void fragment() {
	ALBEDO = BEAM;
	ALPHA = shaft_alpha;
}

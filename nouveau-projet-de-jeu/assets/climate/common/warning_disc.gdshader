shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled;
// The warning disc of every climate event, GDD table 6's zone shown in translucent red, as the preview draws it (its
// lines 304-308 and 600-601): WarningDisc's 15 m disc round the root, whose rim from 14.45 m has vertex colour alpha 1,
// laid on the ground or the sea (warning_disc.gdshaderinc). It is alert red and unlit, like the preview's emissive
// disc. Through the warning its fill pulses at 0.25 ± 0.08 and its rim shows at 0.9; from 0.3 s before the event they
// settle, over 1.5 s, to 0.07 and 0.38. It fades in over the first 0.4 s and out with Clearing, and as in the preview
// it is not drawn at all once its fill is FADED or less. WarningDisc draws it at priority 2: after the ash blanket and
// before the wave's water, through which it shows faintly.

#include "res://assets/climate/common/warning_disc.gdshaderinc"

const vec3 ALERT = vec3(1.0, 0.231373, 0.188235); // #ff3b30, the only red of the effects
const int CLEARING = 2; // Clearing's channel in the curve table's row 0
const float FADED = 0.005; // a fill this faint is not drawn, nor is the rim

varying flat float disc_alpha;

void vertex() {
	VERTEX.y = disc_height(VERTEX.xz);
	float t = run_time;
	float settled = smoothstep(phase_times.x - 0.3, phase_times.x + 1.2, t);
	float shown = (1.0 - curve(0, CLEARING, t)) * smoothstep(0.0, 0.4, t);
	float fill = mix(0.25 + 0.08 * sin(5.0 * t), 0.07, settled) * shown;
	float rim = mix(0.9, 0.38, settled) * shown;
	disc_alpha = fill > FADED ? mix(fill, rim, COLOR.a) : 0.0;
}

void fragment() {
	if (disc_alpha <= 0.0) {
		discard;
	}
	ALBEDO = ALERT;
	ALPHA = disc_alpha;
}

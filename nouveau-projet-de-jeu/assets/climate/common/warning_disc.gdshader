shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled;
// The warning disc of every climate event, GDD table 6's zone shown in translucent red, as the preview draws it (its
// lines 304-308 and 600-601): WarningDisc's 15 m disc round the root, whose rim from 14.45 m has vertex colour alpha 1,
// laid on the ground or the sea and faded with the run by warning_disc.gdshaderinc (disc_height, disc_alpha). It is
// alert red and unlit, like the preview's emissive disc. WarningDisc draws it at priority 2: after the ash blanket and
// before the wave's water, through which it shows faintly.

#include "res://assets/climate/common/warning_disc.gdshaderinc"

const vec3 ALERT = vec3(1.0, 0.231373, 0.188235); // #ff3b30, the only red of the effects

varying flat float shown_alpha;

void vertex() {
	VERTEX.y = disc_height(VERTEX.xz);
	shown_alpha = disc_alpha(run_time, COLOR.a);
}

void fragment() {
	if (shown_alpha <= 0.0) {
		discard;
	}
	ALBEDO = ALERT;
	ALPHA = shown_alpha;
}

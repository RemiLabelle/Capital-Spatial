shader_type spatial;
render_mode unshaded, cull_disabled;
// For tests (climate_look_test.gd): checks the warning disc's alpha (warning_disc.gdshaderinc's disc_alpha) at CHECKS
// moments of the run, each on the fill or on the rim. It draws check i as the column x = i of a viewport CHECKS pixels
// wide: white when disc_alpha(moments[i].x, moments[i].y) is within TOLERANCE of wanted[i], black when not. It is
// drawn on a 2 × 2 quad, which it stretches over the whole viewport; an effect's run sends it the curves and the
// phases' lengths as it sends the disc.

#include "res://assets/climate/common/warning_disc.gdshaderinc"

const int CHECKS = 8;
const float TOLERANCE = 0.002;

uniform vec2 moments[CHECKS]; // the run time in s, and the rim's mark: 0 on the fill, 1 on the rim
uniform float wanted[CHECKS];

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.0, 1.0);
}

void fragment() {
	int i = clamp(int(FRAGCOORD.x), 0, CHECKS - 1);
	ALBEDO = vec3(abs(disc_alpha(moments[i].x, moments[i].y) - wanted[i]) < TOLERANCE ? 1.0 : 0.0);
}

shader_type spatial;
render_mode unshaded, cull_disabled;
// For tests (climate_look_test.gd): checks the warning disc's height function (warning_disc.gdshaderinc, which includes
// climate_place.gdshaderinc) at POINTS points of the zone. It draws point i as the column x = i of a viewport POINTS
// pixels wide: white when the disc's height there is within TOLERANCE of wanted[i], black when not. It is drawn on a
// 2 × 2 quad, which it stretches over the whole viewport; an effect's run sends it the ground and the sea as it sends
// the disc.

#include "res://assets/climate/common/warning_disc.gdshaderinc"

const int POINTS = 64;
const float TOLERANCE = 0.03; // m

uniform vec2 points[POINTS]; // on the event frame's x/z plane, in metres
uniform float wanted[POINTS]; // m above the root

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.0, 1.0);
}

void fragment() {
	int i = clamp(int(FRAGCOORD.x), 0, POINTS - 1);
	ALBEDO = vec3(abs(disc_height(points[i]) - wanted[i]) < TOLERANCE ? 1.0 : 0.0);
}

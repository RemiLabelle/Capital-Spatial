shader_type spatial;
render_mode unshaded, blend_add, cull_disabled;
// The glow round the eruption's lava: the river's 3.6 m and the fissures' 2.2 m, orange, added to what is behind it, pulsing
// at 5 rad/s, strongest in the middle of its strip and dying as the lava cools. It draws at priority 4, over the core.

#include "res://assets/climate/eruption/lava_ribbon.gdshaderinc"

varying float along;
varying float side;
varying flat float strength;

void vertex() {
	VERTEX += NORMAL * UV.y * lava_glow_half(run_time);
	along = UV.x;
	side = UV.y;
	float base = kind == 0 ? 0.3 : 0.22 + 0.4 * curve(0, LAVA_STRENGTH, run_time);
	strength = base * lava_hot(run_time) * lava_pulse(run_time) * curve(0, LAVA_PRESENCE, run_time);
}

void fragment() {
	if (along > lava_reveal(run_time) || strength <= 0.002) {
		discard;
	}
	float across = 1.0 - abs(side);
	ALBEDO = LAVA;
	ALPHA = strength * across * across;
}

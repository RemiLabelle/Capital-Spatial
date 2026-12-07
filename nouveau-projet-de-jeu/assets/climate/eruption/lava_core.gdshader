shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled;
// The core of the eruption's lava: the river (1.1 m wide) and the fissures (0.32 to 0.72 m wide with Strength), orange
// #ff8a1f with #ffc94a highlights while hot, #3a2a22 crust once cooled over the first 2 s of the dissipation, fading to
// nothing with Presence over the last second. It draws at priority 3, under its glow.

#include "res://assets/climate/eruption/lava_ribbon.gdshaderinc"

varying float along;
varying flat float hot;
varying flat float opacity;

void vertex() {
	VERTEX += NORMAL * UV.y * lava_core_half(run_time);
	along = UV.x;
	hot = lava_hot(run_time);
	opacity = curve(0, LAVA_PRESENCE, run_time);
}

void fragment() {
	if (along > lava_reveal(run_time) || opacity <= 0.002) {
		discard;
	}
	float shine = 0.25 + 0.2 * sin(along * 60.0 - run_time * 2.0);
	ALBEDO = mix(LAVA_CRUST, mix(LAVA, LAVA_HIGH, shine), hot);
	ALPHA = opacity;
}

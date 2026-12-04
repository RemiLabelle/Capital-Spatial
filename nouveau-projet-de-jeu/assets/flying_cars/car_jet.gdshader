shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Beam of light under the lift engines and behind the car.

#include "car_settings.gdshaderinc"

uniform float strength : hint_range(0.0, 2.0) = 0.55;

void fragment() {
	float along = UV.y; // 0 at the engine, 1 at the end of the beam
	float edge = abs(dot(NORMAL, VIEW)); // the beam is thinner where we look along its skin
	float flicker = 0.92 + 0.08 * sin(TIME * 47.0 + along * 9.0);
	ALBEDO = glow_color * strength * engine_power * flicker * pow(1.0 - along, 1.6) * smoothstep(0.0, 0.7, edge);
}

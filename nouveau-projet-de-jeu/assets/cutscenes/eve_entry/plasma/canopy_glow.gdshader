shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The glow on the canopy glass, drawn on a copy of the glass mesh: a sheen that flickers with the plasma outside,
// stronger at grazing angles, seen from outside and from the cockpit. Its pattern is on the glass itself, in the
// mesh's own space, so it does not swim with the camera. It stands 3 mm off the glass so it never z-fights with it.
#include "res://assets/cutscenes/eve_entry/plasma/plasma.gdshaderinc"

uniform float glow : hint_range(0.0, 1.0) = 0.0; // CanopyGlow.Glow
uniform float inflate = 0.003; // m: how far the copy stands off the glass

varying vec3 glass_position;

void vertex() {
	glass_position = VERTEX;
	VERTEX += NORMAL * inflate;
}

void fragment() {
	float grazing = pow(clamp(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.5);
	float n = plasma_fbm(vec2(glass_position.x * 3.0 + glass_position.z * 1.5, glass_position.y * 3.0 + fx_time * 1.8)
		* noise_scale);
	float lit = glow * (0.10 + 0.35 * grazing);
	float strength = lit * (0.6 + 0.8 * n);
	ALBEDO = mix(mid_color, edge_color, 0.25) * strength * brightness;
}

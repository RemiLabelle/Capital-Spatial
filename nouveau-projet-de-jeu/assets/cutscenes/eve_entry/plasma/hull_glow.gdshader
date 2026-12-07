shader_type spatial;
render_mode blend_mix, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
// The hull's glow, drawn on an inflated copy of each outer mesh of the Titan (the hull, the engines, the hatch), so it
// tints the white hull instead of adding to it: the faces that meet the air glow, the nose most, the sides and top
// wrapping back along the flanks, fading toward the tail. ALBEDO is the plasma's colour, ALPHA the glow, so a cold
// face shows the hull as it is. The ship's space (nose toward -Z) comes from to_ship, the mesh's own place in it.
#include "res://assets/cutscenes/eve_entry/plasma/plasma.gdshaderinc"

uniform mat4 to_ship = mat4(1.0); // set by HullGlow: from this mesh's space to the ship's
uniform float inflate = 0.025; // m: how far the copy stands off the hull
uniform float nose_z = -5.1; // m, in the ship's space
uniform float tail_z = 5.1; // m

varying vec3 ship_position;
varying vec3 ship_normal;

void vertex() {
	VERTEX += NORMAL * inflate;
	ship_position = (to_ship * vec4(VERTEX, 1.0)).xyz;
	// mat3(to_ship) turns a normal correctly for a rotation and a uniform scale, which is all the Titan has (titan.glb
	// has no scale); a non-uniform scale in the glb would need the inverse transpose.
	ship_normal = normalize(mat3(to_ship) * NORMAL);
}

void fragment() {
	float meets_air = max(dot(ship_normal, vec3(0.0, 0.0, -1.0)), 0.0);
	// 1 at the nose, 0 at the tail. The edge is kept 0.1 mm (1e-4 m) above the other, so smoothstep never gets lo = hi.
	float front = 1.0 - smoothstep(nose_z, max(tail_z, nose_z + 1e-4), ship_position.z);
	// The sides and the top wrap back along the flanks: faces turned up or out catch the flow.
	float flank = max(ship_normal.y, 0.0) * 0.6 + abs(ship_normal.x) * 0.4;
	float rim = pow(clamp(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.5);
	float n = plasma_fbm(vec2(ship_position.x * 1.3 + ship_position.y * 0.7, ship_position.z * 0.6 - fx_time * 3.0)
		* noise_scale);
	float glow = heat * (meets_air * (0.6 + 0.9 * front) + front * front * (0.25 + 0.6 * rim + 0.5 * flank))
		* (0.55 + 0.9 * n);
	float hot = clamp(heat * (meets_air * 0.9 * front + 0.35 * front + 0.2 * n), 0.0, 1.0);
	ALBEDO = plasma_ramp(hot) * brightness;
	ALPHA = clamp(glow * brightness, 0.0, 1.0);
}

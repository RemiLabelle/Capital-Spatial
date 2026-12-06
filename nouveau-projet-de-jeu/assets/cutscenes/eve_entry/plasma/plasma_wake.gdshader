shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The long wake behind the ship, like a meteor's tail. Its mesh, a PlasmaTubeMesh, has UV.x = turns around it and UV.y
// = 0 where it leaves the ship to 1 at its far end; PlasmaWake gives the height of its middle there, axis_y. The look's
// core and mid colours near the ship, then streaky tail_color, thinning out. Its edges are soft (bright where the eye
// looks through most of it) and it fades near the camera. Seen from far, more of it shows at full strength and it fades
// slower along its length, so the meteor's tail still reads long on a wide shot.
#include "res://assets/cutscenes/eve_entry/plasma/plasma.gdshaderinc"

uniform float trail : hint_range(0.0, 1.0) = 0.0; // how much of the tube shows, from the ship backward
uniform float near_fade = 14.0; // m: closer to the camera than this, the wake fades out
uniform float axis_y = 2.6; // m, in the tube's space (the ship's): the height of its middle where it leaves the ship
uniform float far_from = 150.0; // m from the ship where the far look starts
uniform float far_to = 1800.0; // m from the ship where it is whole

varying float camera_distance;
varying float far; // 0 near the ship, 1 from far_to on

void vertex() {
	vec3 ship = (MODEL_MATRIX * vec4(0.0, axis_y, 0.0, 1.0)).xyz;
	far = smoothstep(far_from, max(far_to, far_from + 1e-4), length(CAMERA_POSITION_WORLD - ship));
	camera_distance = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	float u = UV.y;
	// The tube shows up to trail of its length, fading out from a share of that, a larger one seen from far.
	float shown = (1.0 - smoothstep(trail * mix(0.35, 0.75, far), max(trail, 1e-4), u)) * smoothstep(0.0, 0.04, u);
	float through = pow(min(abs(dot(NORMAL, VIEW)) / max(length(NORMAL), 1e-4), 1.0), 1.6);
	float flow = fx_time * 5.0;
	float streaks = plasma_fbm_wrapped(vec2(UV.x, u * 3.0 - flow), int(round(34.0 * noise_scale)));
	float threads = plasma_fbm_wrapped(vec2(UV.x, u * 1.5 - flow * 1.3), int(round(90.0 * noise_scale)));
	float lines = 0.15 + 4.0 * pow(max(streaks, 0.0), 3.0) + 2.4 * pow(max(threads, 0.0), 4.0);
	// The core and mid colours where it leaves the ship, tail_color along the tail; the brightest threads stay whiter.
	vec3 colour = mix(mix(core_color, mid_color, 0.55), tail_color, smoothstep(0.0, 0.07, u));
	colour = mix(colour, core_color, 0.35 * smoothstep(0.6, 1.0, threads));
	float strength = trail * shown * through * lines * (0.35 + 0.65 * heat) * exp(-u * mix(1.6, 0.6, far));
	strength *= smoothstep(near_fade * 0.3, max(near_fade, 1e-4), camera_distance);
	ALBEDO = colour * strength * brightness;
}

shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The long wake behind the ship, like a meteor's tail. Its mesh, a PlasmaTubeMesh, has UV.x = turns around it and UV.y
// = 0 where it leaves the ship to 1 at its far end. The look's core and mid colours near the ship, then streaky
// tail_color, thinning out. Its edges are soft (bright where the eye looks through most of it) and it fades near the
// camera. The preview's far and chase-camera logic is dropped: the cutscene's camera never goes beyond 150 m of the
// ship, so only the near look remains.
#include "res://assets/cutscenes/eve_entry/plasma/plasma.gdshaderinc"

uniform float trail : hint_range(0.0, 1.0) = 0.0; // how much of the tube shows, from the ship backward
uniform float near_fade = 14.0; // m: closer to the camera than this, the wake fades out

varying float camera_distance;

void vertex() {
	camera_distance = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	float u = UV.y;
	// The tube shows up to trail of its length, fading out from a share of that.
	float shown = (1.0 - smoothstep(trail * 0.35, max(trail, 1e-4), u)) * smoothstep(0.0, 0.04, u);
	float through = pow(min(abs(dot(NORMAL, VIEW)) / max(length(NORMAL), 1e-4), 1.0), 1.6);
	float flow = fx_time * 5.0;
	float streaks = plasma_fbm_wrapped(vec2(UV.x, u * 3.0 - flow), int(round(34.0 * noise_scale)));
	float threads = plasma_fbm_wrapped(vec2(UV.x, u * 1.5 - flow * 1.3), int(round(90.0 * noise_scale)));
	float lines = 0.15 + 4.0 * pow(max(streaks, 0.0), 3.0) + 2.4 * pow(max(threads, 0.0), 4.0);
	// The core and mid colours where it leaves the ship, tail_color along the tail; the brightest threads stay whiter.
	vec3 colour = mix(mix(core_color, mid_color, 0.55), tail_color, smoothstep(0.0, 0.07, u));
	colour = mix(colour, core_color, 0.35 * smoothstep(0.6, 1.0, threads));
	float strength = trail * shown * through * lines * (0.35 + 0.65 * heat) * exp(-u * 1.6);
	strength *= smoothstep(near_fade * 0.3, max(near_fade, 1e-4), camera_distance);
	ALBEDO = colour * strength * brightness;
}

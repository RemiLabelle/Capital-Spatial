shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
// The head of the meteor seen from far away: a soft glare at the nose, white-hot in its middle, on a quad that faces
// the camera, so a ship of 10 m still shows a bright head on a wide shot. Its mesh is a 1 m QuadMesh at the nose. The
// quad is pulled up to 12 m toward the camera, so the hull never hides it, and sized by the depth it is drawn at, so it
// is `size` of the screen's height whatever the distance and the field of view. Close to the camera it is gone (the
// bow shock does that job): it fades in from hidden_closer_than to whole_farther_than metres.
#include "res://assets/cutscenes/eve_entry/plasma/plasma.gdshaderinc"

uniform float size : hint_range(0.0, 1.0) = 0.0; // the quad's height, as a share of the screen's
uniform float hidden_closer_than = 45.0; // m from the camera
uniform float whole_farther_than = 160.0; // m from the camera

varying float fade;

void vertex() {
	vec3 view_centre = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float distance_to_camera = length(view_centre);
	vec3 toward_camera = -view_centre / max(distance_to_camera, 1e-4);
	float pull = min(12.0, distance_to_camera / 2.0);
	vec3 quad_view = view_centre + toward_camera * pull;
	// PROJECTION_MATRIX[1][1] is cot(fov / 2), negative under Compatibility: its abs() before the floor.
	float half_size = size * (-quad_view.z) / max(abs(PROJECTION_MATRIX[1][1]), 1e-4);
	VERTEX = quad_view + vec3(VERTEX.xy * 2.0 * half_size, 0.0);
	fade = smoothstep(hidden_closer_than, max(whole_farther_than, hidden_closer_than + 1e-4), distance_to_camera);
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float core = exp(-r * r * 20.0);
	float halo = exp(-r * r * 4.5) * 0.45;
	float flicker = 0.85 + 0.3 * plasma_noise(vec2(fx_time * 9.0, 7.7));
	vec3 colour = mix(mid_color, core_color, smoothstep(0.1, 0.8, core));
	ALBEDO = colour * (core * 2.5 + halo) * pow(max(heat, 0.0), 0.8) * 1.4 * fade * flicker * brightness;
}

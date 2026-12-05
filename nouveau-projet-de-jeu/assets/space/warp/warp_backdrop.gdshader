shader_type canvas_item;
// The black behind the time warp, with the rings that rush along the tube's wall and the glow of its
// far end. Its alpha is how much of the warp is left, so the host's default blend shows what is
// behind through the fade.
render_mode blend_premul_alpha, unshaded;

#include "warp_space.gdshaderinc"

uniform float opacity;
uniform float ring_gap; // in depth
uniform int rings;

const vec3 RING = vec3(95.0, 141.0, 255.0) / 255.0;
const vec3 HALO = vec3(190.0, 180.0, 255.0) / 255.0;

varying vec2 at; // in H from the view's centre

void vertex() {
	at = VERTEX;
}

// 1 at the centre, falling linearly to 0 at radius.
float falloff(float d, float radius) {
	return max(1.0 - d / radius, 0.0);
}

void fragment() {
	float aa = max(fwidth(at.y), 1e-5);
	vec3 light = vec3(0.0);
	if (tunnel > 0.0) {
		for (int k = 0; k < rings; k++) {
			float z = mod(float(k) * ring_gap - travelled, float(rings) * ring_gap) + NEAR;
			float r = WALL / z * FOCAL;
			// a ring is 1.2 UNIT wide, antialiased over a pixel
			float line = clamp((0.6 * UNIT - abs(length(at - sway * sway_share(z)) - r)) / aa + 0.5, 0.0, 1.0);
			light += RING * 0.2 * tunnel * clamp((FAR - z) / 2.5, 0.0, 1.0) * clamp(r / 0.03, 0.0, 1.0) * line;
		}
	}
	float d = length(at - sway);
	light += HALO * 0.7 * tunnel * falloff(d, 0.24) + vec3(0.9 * tunnel * falloff(d, 0.06));
	COLOR = vec4(light, opacity);
}

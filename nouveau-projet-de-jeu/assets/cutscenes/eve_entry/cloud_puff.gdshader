shader_type spatial;
render_mode cull_back, shadows_disabled;
// A low-poly cloud puff, faceted like Eve's clouds: the normal of each facet is worked out from the screen, so a
// smooth sphere mesh shows as flat facets. Close to the camera it thins out with a dither instead of cutting the view.
// The underside is lit by the sea and the sky (a soft blue-white glow), so a puff seen from below stays a cloud and not
// a flat grey slab, a little more on the facets turned toward the sun, which CloudDeck gives as sun_side.

uniform vec3 cloud_color : source_color = vec3(0.84, 0.85, 0.87);
uniform vec3 belly_color : source_color = vec3(0.74, 0.82, 0.93); // the underside, in the shade
uniform float belly_light = 0.5; // how much the sea and sky light the underside
uniform float near_fade_from = 6.0; // metres: closer than this, the puff is gone
uniform float near_fade_to = 45.0; // metres: farther than this, it is whole. Always more than near_fade_from
uniform float sky_fill = 0.0; // light from the sky on every side
uniform vec3 sun_side = vec3(0.35, 0.15, 0.92); // toward the sun, in world space; any length but 0

varying float camera_distance;
varying float height_in_puff;

void vertex() {
	camera_distance = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	height_in_puff = VERTEX.y;
}

float bayer4(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int index = i.x + i.y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[index] + 0.5) / 16.0;
}

void fragment() {
	// The facet's normal: its length is in square metres and tiny on a puff up close, so its floor is far below that.
	vec3 facet = cross(dFdx(VERTEX), dFdy(VERTEX));
	vec3 flat_normal = facet / max(length(facet), 1e-20);
	if (dot(flat_normal, VIEW) < 0.0) flat_normal = -flat_normal;
	NORMAL = flat_normal;
	float keep = smoothstep(near_fade_from, near_fade_to, camera_distance);
	if (keep < bayer4(FRAGCOORD.xy)) discard;
	float top = smoothstep(-0.6, 0.3, height_in_puff);
	ALBEDO = mix(belly_color, cloud_color, top);
	// The sun lights the tops; the underside gets light from the sea and the sky around, a little more on the facets
	// turned toward the sun (so the facets still read from below).
	vec3 world_normal = (INV_VIEW_MATRIX * vec4(flat_normal, 0.0)).xyz;
	vec3 toward_sun = sun_side / max(length(sun_side), 1e-4);
	float sun_facing = 0.5 + 0.5 * dot(world_normal, toward_sun);
	EMISSION = belly_color * belly_light * (1.0 - top) * (0.5 + 0.7 * sun_facing);
	EMISSION += mix(belly_color, cloud_color, top) * sky_fill;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

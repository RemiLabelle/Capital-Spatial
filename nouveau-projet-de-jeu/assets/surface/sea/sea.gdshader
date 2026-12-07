shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
// The sea on Eve's surface: one flat plane at sea level, about 1 000 m across. It is turquoise and partly see-through,
// so the lagoon's pale sand shows through it. The more water the eye looks through, the more it turns deep blue and
// hides what lies below: the ocean reads deep blue, and the end of the ground, under it, never shows. At grazing
// angles it is lighter and less see-through, as water is. The waves are only in the normal: the plane itself stays
// flat, level with the top of the Water area.
// That look is in sea_look.gdshaderinc, which the climate water patch shares. Here the water the eye looks through
// is read from the depth of what is drawn behind the sea. A climate effect cuts a hole in the sea for its own water.
// The include's path is whole: tools/sea_cost.gd compiles a copy of this code that has no path of its own.

#include "res://assets/surface/sea/sea_look.gdshaderinc"

uniform sampler2D behind_depth : hint_depth_texture, filter_nearest; // how far what is drawn behind the sea is
// The box where the sea is not drawn: its centre (x, z), then its half size along its turned X and across it, in
// metres. At zero, the whole sea is drawn.
instance uniform vec4 cut = vec4(0.0);
instance uniform float cut_angle = 0.0; // rad: the box's turn about +Y, as Godot turns a node

varying vec2 place; // where on the sea, in metres

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

// How many metres of water the eye looks through here: from the surface to what is drawn behind it. Past the end of
// the ground nothing is, and the water is as deep as the camera sees far.
float water_through(vec2 screen_uv, vec3 surface, mat4 inv_projection) {
	float depth = texture(behind_depth, screen_uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(screen_uv, depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(screen_uv * 2.0 - 1.0, depth);
#endif
	vec4 behind = inv_projection * vec4(ndc, 1.0);
	return max(length(behind.xyz / behind.w) - length(surface), 0.0);
}

// Whether the point p of the sea lies in the cut: p from the box's centre, turned back by its turn, is within its
// half sizes. Godot's turn by a takes +X to (cos a, -sin a) and +Z to (sin a, cos a) in (x, z).
bool in_cut(vec2 p) {
	vec2 from_centre = p - cut.xy;
	vec2 turned_back = vec2(cos(cut_angle) * from_centre.x - sin(cut_angle) * from_centre.y,
		sin(cut_angle) * from_centre.x + cos(cut_angle) * from_centre.y);
	return all(lessThan(abs(turned_back), cut.zw));
}

void fragment() {
	float pixel = length(fwidth(place)); // metres of sea one pixel spans here
	NORMAL = sea_normal(place, pixel, VIEW_MATRIX);
	vec4 colour = sea_colour(NORMAL, VIEW, water_through(SCREEN_UV, VERTEX, INV_PROJECTION_MATRIX));
	ALBEDO = colour.rgb;
	ALPHA = colour.a;
	ROUGHNESS = 0.12; // the sun glints on it
	// Last, so the derivatives above see every pixel of the quad.
	if (in_cut(place)) {
		discard;
	}
}

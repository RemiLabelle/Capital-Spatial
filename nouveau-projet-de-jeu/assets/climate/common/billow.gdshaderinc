// A billow, a puff of sand, ash or cloud: an instance of a BillowField, whose mesh is the preview's low-poly
// icosahedron (IcosahedronMesh), on the unit sphere, with one flat normal and one grey (its vertex colour) a face.
// A billow shader places each vertex in vertex() with billow_vertex(), keeps billow_normal_of() in billow_normal, and
// colours the face in fragment() with billow_colour(). The field stands at its root, unturned, so its model frame is
// the root's, the frame sun_dir is in.
#ifndef CLIMATE_BILLOW
#define CLIMATE_BILLOW

#include "res://assets/climate/common/climate_light.gdshaderinc"

varying vec3 billow_normal; // the face's normal in the root's frame

// Godot's turn by `yaw` about +Y: it takes +X to (cos, 0, -sin) and +Z to (sin, 0, cos).
mat3 billow_turn(float yaw) {
	return mat3(vec3(cos(yaw), 0.0, -sin(yaw)), vec3(0.0, 1.0, 0.0), vec3(sin(yaw), 0.0, cos(yaw)));
}

// The mesh's `vertex` placed in the root's frame: the billow `size` metres across its radius, flattened along y by
// `flatten` (1 keeps it round), turned by `yaw` and centred on `centre`.
vec3 billow_vertex(vec3 vertex, vec3 centre, float size, float flatten, float yaw) {
	return centre + billow_turn(yaw) * (vertex * vec3(size, size * flatten, size));
}

// The face's unit normal in the root's frame from the mesh's `normal`. A squash along y tilts a face's normal the other
// way: the normal is divided by the flattening before it is normalised.
vec3 billow_normal_of(vec3 normal, float flatten, float yaw) {
	return billow_turn(yaw) * normalize(normal / vec3(1.0, max(flatten, 1e-3), 1.0));
}

// The face's colour: `base` times its grey (the vertex colour), lit on its `normal` (billow_normal), with `emissive` of
// it shining whatever the light.
vec3 billow_colour(vec3 base, vec3 grey, vec3 normal, float emissive) {
	return climate_lit(base * grey, normalize(normal), emissive);
}

#endif

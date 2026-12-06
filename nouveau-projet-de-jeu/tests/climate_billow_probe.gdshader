shader_type spatial;
render_mode unshaded;
// For tests (climate_fields_test.gd): one billow of a BillowField, at the origin, 1 m across its radius, not flattened
// and at yaw 0, lit by billow.gdshaderinc with no emissive share. With face_ids it draws instead each face's index f
// as a red of 100 + 5·f in 255ths, so that a test knows which face each pixel shows. The reds stay above the dark
// values the Compatibility renderer crushes (below about 84/255 its output falls short of what was drawn).

#include "res://assets/climate/common/billow.gdshaderinc"

uniform bool face_ids = false;

varying flat int face; // the mesh holds three corners a face, in the faces' order

void vertex() {
	face = VERTEX_ID / 3;
	billow_normal = billow_normal_of(NORMAL, 1.0, 0.0);
	VERTEX = billow_vertex(VERTEX, vec3(0.0), 1.0, 1.0, 0.0);
}

void fragment() {
	if (face_ids) {
		ALBEDO = vec3(float(100 + 5 * face) / 255.0, 0.0, 0.0);
	} else {
		ALBEDO = billow_colour(vec3(1.0), COLOR.rgb, billow_normal, 0.0);
	}
}

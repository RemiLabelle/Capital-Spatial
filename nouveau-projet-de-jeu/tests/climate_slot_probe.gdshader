shader_type spatial;
render_mode unshaded, cull_disabled;
// For tests (climate_fields_test.gd): draws slot i of a field as the pixel at x = i of a viewport `slots` pixels wide
// and one tall, white when climate_slots.gdshaderinc's rule says it is alive at run_time, black when not. The field
// is a MultiMesh of the sprite's quad, whose corners stand at ±1.

#include "res://assets/climate/common/climate_slots.gdshaderinc"

uniform float life; // s
uniform float slots;
uniform float accept_scale;
uniform int rate_row;
uniform int rate_channel;

varying flat float alive;

void vertex() {
	uint cycle;
	float age;
	float birth;
	alive = slot_alive(uint(INSTANCE_ID), life, slots, accept_scale, rate_row, rate_channel, cycle, age, birth)
		? 1.0 : 0.0;
	float column = (float(INSTANCE_ID) + 0.5 + 0.5 * VERTEX.x) / max(slots, 1.0);
	POSITION = vec4(column * 2.0 - 1.0, VERTEX.y, 0.0, 1.0);
}

void fragment() {
	ALBEDO = vec3(alive);
}

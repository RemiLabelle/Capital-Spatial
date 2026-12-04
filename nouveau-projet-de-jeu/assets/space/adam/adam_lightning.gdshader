shader_type spatial;
render_mode blend_add, depth_draw_never, shadows_disabled, ambient_light_disabled, specular_disabled;
// The lightning bolts of the storms. They travel and spin with their storm, and are only there while they strike.
// Each bolt is a thin bright tube inside a wide weak one. Both are brighter in the middle than at the edge: that looks like a soft glow.
#include "adam_storms.gdshaderinc"

varying vec3 place; // where this point is now, seen from the centre of the planet
varying flat float power; // how bright this bolt is now

void vertex() {
	// Two numbers were stored in UV in Blender (UV map "ForShader"): the storm (0 to 2) and the strike (1 to 3) this bolt belongs to.
	// Strike 0 has no bolts of its own: it shows them all
	int storm = int(round(UV.x));
	int number = int(round(UV.y));
	power = smoothstep(0.2, 0.35, max(strike(storm, number, TIME), strike(storm, 0, TIME))); // it goes out quickly, while the light in the dust still fades
	if (power > 0.0) {
		float spin = hour_angle(SPINS_PER_HOUR, TIME);
		float travel = hour_angle(TRAVELS_PER_HOUR, TIME);
		VERTEX = turn_around(turn_around(VERTEX, STORM[storm].xyz, spin), POLE, travel);
		NORMAL = turn_around(turn_around(NORMAL, STORM[storm].xyz, spin), POLE, travel);
	} else {
		VERTEX = vec3(0.0); // no strike: the whole bolt shrinks to one point and is not drawn
	}
	place = VERTEX;
}

void fragment() {
	float middle = max(dot(NORMAL, VIEW), 0.0); // 1 = the middle of the tube, 0 = its edge
	ALBEDO = COLOR.rgb * power * 1.1 * middle * middle; // 1.1: the thin tube gets so bright that its middle is white
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 sun = normalize(LIGHT * mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX)); // from the camera's view back to the planet
		DIFFUSE_LIGHT += (1.0 - smoothstep(-0.25, 0.1, dot(normalize(place), sun))) * LIGHT_COLOR / PI; // by day you do not see them
	}
}

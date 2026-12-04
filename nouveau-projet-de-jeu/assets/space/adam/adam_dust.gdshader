shader_type spatial;
render_mode ambient_light_disabled; // the night is painted below (night_light)
// Everything on Adam that is made of dust. Two materials use this shader:
// the storms and the small clouds travel around the planet; the dust devils and the smoke of the volcano stay where they are.
#include "adam_light.gdshaderinc"

group_uniforms dust;
uniform bool travels = true; // true: goes around the planet with the storms. false: stays in its place and spins faster (dust devils)
uniform float see_through : hint_range(0.0, 1.0) = 0.45; // how much of the lightning inside the dust shines through it

const float DEVIL_SPINS_PER_HOUR = 450.0; // one turn in 8 s

varying vec3 place; // this point, and the direction of its facet, as seen from the storms
varying vec3 facet;
varying flat vec3 flash; // how bright each of the three storms is now

// The eye that a piece of dust spins around. Its longitude and latitude were stored in UV in Blender (UV map "ForShader").
vec3 eye_direction(vec2 uv) {
	float lon = uv.x * TAU;
	float lat = (uv.y - 0.5) * PI;
	return vec3(cos(lat) * cos(lon), sin(lat), -cos(lat) * sin(lon));
}

void vertex() {
	if (UV.y > 0.001) { // 0 = a piece that does not spin: a small cloud, the smoke
		float spin = hour_angle(travels ? SPINS_PER_HOUR : DEVIL_SPINS_PER_HOUR, TIME);
		VERTEX = turn_around(VERTEX, eye_direction(UV), spin);
		NORMAL = turn_around(NORMAL, eye_direction(UV), spin);
	}
	if (travels) {
		float travel = hour_angle(TRAVELS_PER_HOUR, TIME);
		VERTEX = turn_around(VERTEX, POLE, travel);
		NORMAL = turn_around(NORMAL, POLE, travel);
	}
	place = seen_from_storms(VERTEX, TIME);
	facet = seen_from_storms(NORMAL, TIME);
	flash = vec3(storm_flash(0, TIME), storm_flash(1, TIME), storm_flash(2, TIME));
}

void fragment() {
	ALBEDO = painted(COLOR.rgb);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float facing = dot(NORMAL, LIGHT); // 1 = the facet looks at the light, -1 = it looks away
	vec3 day = day_light(facing) * ATTENUATION;
	vec3 night = vec3(0.0);
	if (LIGHT_IS_DIRECTIONAL) { // only the sun makes night, bounce and storm light. A lamp just uses day_light
		vec3 sun = seen_from_storms(normalize(LIGHT * mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX)), TIME); // from the camera's view back to the planet
		float sun_height = dot(normalize(place), sun);
		day = add_bounce(day, sun_height);
		night = all_night_light(day, dot(NORMAL, VIEW), dot(-VIEW, LIGHT), facing, flash, place, facet, sun, see_through);
		SPECULAR_LIGHT += night_air(sun_height) * LIGHT_COLOR / PI; // unlike DIFFUSE_LIGHT, this is not multiplied by the colour of the dust
	}
	DIFFUSE_LIGHT += (day + night) * LIGHT_COLOR * 1.06 / PI;
}

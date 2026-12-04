shader_type spatial;
render_mode ambient_light_disabled; // the night is painted below (night_light)
// The ground of Adam: sand, rocks and the volcano. The colour of each facet was painted in Blender ("Paint").
// Same idea as on Eve, plus what the storms do: by day their shadow on the sand, at night their lightning.
#include "adam_light.gdshaderinc"

varying vec3 place; // this point, and the direction of its facet, as seen from the storms
varying vec3 facet;
varying flat vec3 flash; // how bright each of the three storms is now

void vertex() {
	place = seen_from_storms(VERTEX, TIME);
	facet = seen_from_storms(NORMAL, TIME);
	flash = vec3(storm_flash(0, TIME), storm_flash(1, TIME), storm_flash(2, TIME));
}

void fragment() {
	ALBEDO = painted(COLOR.rgb);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

// 1 = this point lies in the shadow of the storm. Walk from here towards the sun, up to the height of the storms, and look if there is an arm.
float storm_shadow(int storm, vec3 p, vec3 sun, float time) {
	float b = dot(p, sun);
	float away = sqrt(max(b * b + STORM_HEIGHT * STORM_HEIGHT - dot(p, p), 0.0)) - b; // max: the top of the volcano is higher than the storms
	vec3 up = normalize(p + sun * away);
	vec3 eye = STORM[storm].xyz;
	float r = STORM_HEIGHT * acos(clamp(dot(up, eye), -1.0, 1.0)) / STORM[storm].w; // 0 = the eye, 1 = the end of the arms
	if (r > 1.1) {
		return 0.0;
	}
	vec3 east = normalize(cross(POLE, eye));
	float angle = atan(dot(up, cross(eye, east)), dot(up, east)) - hour_angle(SPINS_PER_HOUR, time) - STORM_START[storm];
	float arms = cos(3.0 * (angle + STORM_SWEEP * log(max(r, 0.1) * 9.0 / 2.6))); // 9.0 and 2.6: the numbers the spiral was modelled with in Blender
	float ring = 1.0 - smoothstep(0.50, 0.62, r); // the arms grow together around the eye
	return smoothstep(0.2, 0.28, r) * max(ring, smoothstep(-0.25, 0.1, arms - 1.1 * smoothstep(0.55, 1.05, r)));
}

void light() {
	float facing = dot(NORMAL, LIGHT); // 1 = the facet looks at the light, -1 = it looks away
	vec3 day = day_light(facing) * ATTENUATION;
	vec3 night = vec3(0.0);
	if (LIGHT_IS_DIRECTIONAL) { // only the sun makes night, bounce and storm light. A lamp just uses day_light
		vec3 sun = seen_from_storms(normalize(LIGHT * mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX)), TIME); // from the camera's view back to the planet
		float sun_height = dot(normalize(place), sun);
		day = add_bounce(day, sun_height);
		float sunny = smoothstep(-0.4, 0.1, facing); // a facet that gets no sun has no shadow of a storm either
		for (int storm = 0; storm < 3 && sunny > 0.0; storm++) {
			day *= mix(vec3(1.0), vec3(0.46, 0.36, 0.37), sunny * storm_shadow(storm, place, sun, TIME));
		}
		night = all_night_light(day, dot(NORMAL, VIEW), dot(-VIEW, LIGHT), facing, flash, place, facet, sun, 0.0);
		SPECULAR_LIGHT += night_air(sun_height) * LIGHT_COLOR / PI; // unlike DIFFUSE_LIGHT, this is not multiplied by the colour of the ground
	}
	DIFFUSE_LIGHT += (day + night) * LIGHT_COLOR * 1.06 / PI;
}

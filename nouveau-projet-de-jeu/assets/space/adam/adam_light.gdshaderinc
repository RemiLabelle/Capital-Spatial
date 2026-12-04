// How light falls on Adam. Shared by the ground (adam_surface) and the dust (adam_dust).
#include "adam_storms.gdshaderinc"

group_uniforms day;
uniform float softness : hint_range(0.0, 1.0) = 0.4; // how far the sunlight creeps around a corner: a little on sand, a lot on dust
uniform vec3 bounce : source_color = vec3(0.64, 0.55, 0.5); // the hot sand throws light into the shadows: by day they stay warm, not black

group_uniforms night;
uniform vec3 night_tint : source_color = vec3(0.06, 0.05, 0.16); // the weak light of the night sky
uniform vec3 night_veil : source_color = vec3(0.007, 0.005, 0.024); // blue air in front of the ground: without it, orange sand turns brown in the dark

group_uniforms storms;
uniform vec3 flash_color : source_color = vec3(1.0, 0.62, 0.26); // the light inside the storms
uniform float lightning : hint_range(0.0, 8.0) = 3.4; // how strong that light is on this surface
uniform float lightning_limit : hint_range(0.5, 4.0) = 1.5; // it never gets brighter than this. Much for dust, less for the ground: too much light turns orange sand into plain yellow
uniform float lightning_reach : hint_range(1.0, 20.0) = 10.5; // how far it goes, in metres

// The .glb stores the colours as linear light. This gives back the colours that were painted in Blender.
vec3 painted(vec3 stored) {
	return mix(1.055 * pow(stored, vec3(1.0 / 2.4)) - 0.055, stored * 12.92, lessThan(stored, vec3(0.0031308)));
}

// facing: 1 = the facet looks at the light, -1 = it looks away. Red fades last: that makes the evening warm.
vec3 day_light(float facing) {
	float light = clamp((facing + softness) / (1.0 + softness), 0.0, 1.0);
	light *= 1.15 * light / (light + 0.15); // the last light fades slowly: neighbouring facets never jump from orange to blue
	return pow(vec3(light), vec3(0.75, 1.0, 1.25));
}

// Fills the shadows of the day. sun_height: 1 = noon, 0 = the sun is on the horizon, less than 0 = night.
vec3 add_bounce(vec3 day, float sun_height) {
	return day + bounce * smoothstep(-0.05, 0.55, sun_height) * (1.0 - day);
}

// The night sky shines from above and from the north, and the hollows lie deeper in the dark than the crests: so the dunes can be read at night.
vec3 night_light(vec3 facet, vec3 p) {
	float open = 0.5 + 0.5 * dot(facet, normalize(normalize(p) + POLE));
	float crest = smoothstep(28.5, 33.0, length(p)); // 0 = between the dunes, 1 = on top
	return night_tint * mix(0.85, 1.15, open) * mix(0.55, 1.2, crest);
}

vec3 night_air(float sun_height) {
	return night_veil * (1.0 - smoothstep(-0.35, 0.1, sun_height));
}

// When you look towards the sun, the edge of the planet catches the warm light of the air behind it.
const vec3 RIM_COLOR = vec3(1.0, 0.34, 0.055); // orange, as linear light
vec3 rim_light(float facing_me, float towards_sun, float facing) {
	float edge = pow(1.0 - clamp(facing_me, 0.0, 1.0), 5.0);
	return 1.5 * RIM_COLOR * edge * smoothstep(0.2, 0.9, towards_sun) * smoothstep(-0.6, 0.1, facing);
}

// The light of one storm. p, facet and sun are "seen from the storms" (see adam_storms).
// see_through: 0 = only facets that look at the storm are lit, 1 = the light goes through everything.
vec3 storm_light(int storm, float flash, vec3 p, vec3 facet, vec3 sun, float see_through) {
	vec3 eye = STORM[storm].xyz;
	vec3 way = eye * (STORM_HEIGHT + 1.8) - p; // from this point to the heart of the storm, in the middle of the eye
	float far = length(way) / lightning_reach;
	float light = flash * lightning * (1.0 - smoothstep(1.0, 2.4, far)) / (1.0 + pow(far, 4.0));
	light *= 1.0 - 0.8 * smoothstep(-0.15, 0.25, dot(eye, sun)); // weaker where it is day
	light = lightning_limit * (1.0 - exp(-light / lightning_limit));
	vec3 color = mix(flash_color, vec3(1.0, 0.95, 0.85), min(0.35 * light, 1.0)); // whiter when it is strong
	float facing = clamp((dot(facet, normalize(way)) + 0.4) / 1.4, 0.0, 1.0); // it creeps around corners, like the sunlight
	return color * light * mix(facing, 1.0, see_through);
}

// Everything that can be seen when the sun is gone: the night sky, the warm edge of the planet and the light of the three storms.
// day: the sunlight on this facet. facing_me, towards_sun and facing: see rim_light. The others: see storm_light.
vec3 all_night_light(vec3 day, float facing_me, float towards_sun, float facing, vec3 flash, vec3 p, vec3 facet, vec3 sun, float see_through) {
	vec3 night = night_light(facet, p) + rim_light(facing_me, towards_sun, facing);
	for (int storm = 0; storm < 3; storm++) {
		night += storm_light(storm, flash[storm], p, facet, sun, see_through);
	}
	return night * (1.0 - 0.8 * day.g); // you do not see a lamp in full sun
}

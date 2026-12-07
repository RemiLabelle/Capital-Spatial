// The look of Eve's sea, which sea.gdshader and the climate water patch share, so that the patch at rest is the sea:
// its colours, how see-through it is and its waves. Each shader finds for itself how many metres of water the eye
// looks through, which sets how deep blue and how opaque the sea is there. The waves are only in the normal.
// It declares wave(), sea_normal() and sea_colour(). Include it before any varying or uniform named place: Godot
// refuses sea_normal()'s argument of that name once a global has it.

uniform vec3 water_color : source_color = vec3(0.12, 0.70, 0.72); // seen from above
uniform vec3 grazing_color : source_color = vec3(0.62, 0.90, 0.92); // seen at a grazing angle
uniform vec3 deep_color : source_color = vec3(0.02, 0.28, 0.48); // seen through deep water
uniform float clear_metres : hint_range(0.5, 50.0) = 6.0; // through this much water, the sea is 63 % deep_color
uniform float opacity : hint_range(0.0, 1.0) = 0.55; // seen from above; it rises to 1 at grazing angles
uniform float wave_slope : hint_range(0.0, 0.5) = 0.08; // how steep the longest wave is
uniform float waves_per_hour : hint_range(0.0, 3600.0, 1.0) = 900.0; // crests of the longest wave passing a point in an hour. Whole numbers only
// Above 2, wave()'s smoothstep lower edge: smoothstep(e, e, x) is undefined.
uniform float sharp_pixels : hint_range(3.0, 32.0) = 8.0; // a wave drawn over fewer pixels than this fades flat

// The slope one wave gives the surface at p. It runs along `way`, `wavelength` metres from crest to crest, and
// `per_hour` of its crests pass a point in an hour. Far away, or at a grazing angle, one pixel spans `pixel` metres
// of sea: a wave drawn over too few pixels would alias into moiré, so it fades flat there, the short waves first.
vec2 wave(vec2 p, vec2 way, float wavelength, float per_hour, float steepness, float pixel) {
	// Godot restarts TIME every hour. A whole number of crests per hour hides that jump.
	float phase = fract(TIME / 3600.0 * round(per_hour)) * TAU;
	float sharp = smoothstep(2.0, sharp_pixels, wavelength / pixel);
	return sharp * steepness * way * cos(dot(p, way) * TAU / wavelength - phase);
}

// The sea's normal in view space at `place`, a point of the sea in metres, where one pixel spans `pixel` metres:
// the three waves, which tilt the level surface.
vec3 sea_normal(vec2 place, float pixel, mat4 view_matrix) {
	vec2 slope = wave(place, normalize(vec2(1.0, 0.35)), 9.0, waves_per_hour, wave_slope, pixel)
		+ wave(place, normalize(vec2(-0.45, 1.0)), 5.5, waves_per_hour * 1.25, wave_slope * 0.6, pixel)
		+ wave(place, normalize(vec2(0.8, -0.7)), 3.2, waves_per_hour * 1.6, wave_slope * 0.35, pixel);
	return normalize((view_matrix * vec4(normalize(vec3(-slope.x, 1.0, -slope.y)), 0.0)).xyz);
}

// The sea's ALBEDO in rgb and its ALPHA in a, where its view-space `normal` faces the eye along `view` (toward the
// eye) through `water_through` metres of water. The more water, the deeper blue and the less see-through; at grazing
// angles it is lighter and less see-through, as water is.
vec4 sea_colour(vec3 normal, vec3 view, float water_through) {
	float grazing = pow(1.0 - clamp(dot(normal, view), 0.0, 1.0), 4.0);
	float deep = 1.0 - exp(-water_through / max(clear_metres, 0.5));
	return vec4(mix(mix(water_color, deep_color, deep), grazing_color, grazing),
		mix(mix(opacity, 1.0, deep), 1.0, grazing));
}

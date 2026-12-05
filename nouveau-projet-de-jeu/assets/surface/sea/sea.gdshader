shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
// The sea on Eve's surface: one flat plane at sea level, about 1 000 m across. It is turquoise and partly see-through,
// so the lagoon's pale sand shows through it and the ocean's dark seabed makes it deep blue. At grazing angles it is
// lighter and less see-through, as water is. The waves are only in the normal: the plane itself stays flat, level
// with the top of the Water area.

uniform vec3 water_color : source_color = vec3(0.12, 0.70, 0.72); // seen from above
uniform vec3 grazing_color : source_color = vec3(0.62, 0.90, 0.92); // seen at a grazing angle
uniform float opacity : hint_range(0.0, 1.0) = 0.55; // seen from above; it rises to 1 at grazing angles
uniform float wave_slope : hint_range(0.0, 0.5) = 0.08; // how steep the longest wave is
uniform float waves_per_hour : hint_range(0.0, 3600.0, 1.0) = 900.0; // crests of the longest wave passing a point in an hour. Whole numbers only

varying vec2 place; // where on the sea, in metres

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

// The slope one wave gives the surface at p. It runs along `way`, `wavelength` metres from crest to crest, and
// `per_hour` of its crests pass a point in an hour.
vec2 wave(vec2 p, vec2 way, float wavelength, float per_hour, float steepness) {
	// Godot restarts TIME every hour. A whole number of crests per hour hides that jump.
	float phase = fract(TIME / 3600.0 * round(per_hour)) * TAU;
	return steepness * way * cos(dot(p, way) * TAU / wavelength - phase);
}

void fragment() {
	vec2 slope = wave(place, normalize(vec2(1.0, 0.35)), 9.0, waves_per_hour, wave_slope)
		+ wave(place, normalize(vec2(-0.45, 1.0)), 5.5, waves_per_hour * 1.25, wave_slope * 0.6)
		+ wave(place, normalize(vec2(0.8, -0.7)), 3.2, waves_per_hour * 1.6, wave_slope * 0.35);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-slope.x, 1.0, -slope.y)), 0.0)).xyz);
	float grazing = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(water_color, grazing_color, grazing);
	ALPHA = mix(opacity, 1.0, grazing);
	ROUGHNESS = 0.12; // the sun glints on it
}

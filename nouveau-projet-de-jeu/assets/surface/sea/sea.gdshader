shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
// The sea on Eve's surface: one flat plane at sea level, about 1 000 m across. It is turquoise and partly see-through,
// so the lagoon's pale sand shows through it. The more water the eye looks through, the more it turns deep blue and
// hides what lies below: the ocean reads deep blue, and the end of the ground, under it, never shows. At grazing
// angles it is lighter and less see-through, as water is. The waves are only in the normal: the plane itself stays
// flat, level with the top of the Water area.

uniform vec3 water_color : source_color = vec3(0.12, 0.70, 0.72); // seen from above
uniform vec3 grazing_color : source_color = vec3(0.62, 0.90, 0.92); // seen at a grazing angle
uniform vec3 deep_color : source_color = vec3(0.02, 0.28, 0.48); // seen through deep water
uniform float clear_metres : hint_range(0.5, 50.0) = 6.0; // through this much water, the sea is 63 % deep_color
uniform float opacity : hint_range(0.0, 1.0) = 0.55; // seen from above; it rises to 1 at grazing angles
uniform sampler2D behind_depth : hint_depth_texture, filter_nearest; // how far what is drawn behind the sea is
uniform float wave_slope : hint_range(0.0, 0.5) = 0.08; // how steep the longest wave is
uniform float waves_per_hour : hint_range(0.0, 3600.0, 1.0) = 900.0; // crests of the longest wave passing a point in an hour. Whole numbers only
// Above 2, wave()'s smoothstep lower edge: smoothstep(e, e, x) is undefined.
uniform float sharp_pixels : hint_range(3.0, 32.0) = 8.0; // a wave drawn over fewer pixels than this fades flat

varying vec2 place; // where on the sea, in metres

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

// The slope one wave gives the surface at p. It runs along `way`, `wavelength` metres from crest to crest, and
// `per_hour` of its crests pass a point in an hour. Far away, or at a grazing angle, one pixel spans `pixel` metres
// of sea: a wave drawn over too few pixels would alias into moiré, so it fades flat there, the short waves first.
vec2 wave(vec2 p, vec2 way, float wavelength, float per_hour, float steepness, float pixel) {
	// Godot restarts TIME every hour. A whole number of crests per hour hides that jump.
	float phase = fract(TIME / 3600.0 * round(per_hour)) * TAU;
	float sharp = smoothstep(2.0, sharp_pixels, wavelength / pixel);
	return sharp * steepness * way * cos(dot(p, way) * TAU / wavelength - phase);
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

void fragment() {
	float pixel = length(fwidth(place)); // metres of sea one pixel spans here
	vec2 slope = wave(place, normalize(vec2(1.0, 0.35)), 9.0, waves_per_hour, wave_slope, pixel)
		+ wave(place, normalize(vec2(-0.45, 1.0)), 5.5, waves_per_hour * 1.25, wave_slope * 0.6, pixel)
		+ wave(place, normalize(vec2(0.8, -0.7)), 3.2, waves_per_hour * 1.6, wave_slope * 0.35, pixel);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-slope.x, 1.0, -slope.y)), 0.0)).xyz);
	float grazing = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	float deep = 1.0 - exp(-water_through(SCREEN_UV, VERTEX, INV_PROJECTION_MATRIX) / clear_metres);
	ALBEDO = mix(mix(water_color, deep_color, deep), grazing_color, grazing);
	ALPHA = mix(mix(opacity, 1.0, deep), 1.0, grazing);
	ROUGHNESS = 0.12; // the sun glints on it
}

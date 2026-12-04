shader_type spatial;
// Surface of Eve: islands, plants, sea and clouds. The colour of each facet was painted in Blender ("Paint").

uniform float sun_glint : hint_range(0.0, 2.0) = 0.0; // 1 for the sea: the sun sparkles on it
uniform float turns_per_hour : hint_range(0.0, 60.0, 1.0) = 0.0; // for the clouds: how fast they travel around the planet. Whole numbers only
uniform vec3 night_tint : source_color = vec3(0.10, 0.13, 0.26); // weak blue light on the side away from the sun

void vertex() {
	if (turns_per_hour > 0.0) {
		// Godot restarts TIME every hour. A whole number of turns per hour hides that jump.
		float angle = fract(TIME / 3600.0 * round(turns_per_hour)) * TAU;
		mat2 turn = mat2(vec2(cos(angle), -sin(angle)), vec2(sin(angle), cos(angle)));
		VERTEX.xz = turn * VERTEX.xz;
		NORMAL.xz = turn * NORMAL.xz;
	}
}

void fragment() {
	// The .glb stores the colours as linear light. Back to the colours that were painted:
	ALBEDO = mix(1.055 * pow(COLOR.rgb, vec3(1.0 / 2.4)) - 0.055, COLOR.rgb * 12.92, lessThan(COLOR.rgb, vec3(0.0031308)));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0; // the sparkle of the sea is made below
}

// How the sun paints the planet. It replaces Godot's standard lighting, like on the asteroids:
// the light gets warmer near the evening line, and the night side is dark blue instead of flat black.
void light() {
	float facing = dot(NORMAL, LIGHT); // 1 = the facet looks at the light, -1 = it looks away
	vec3 day = pow(vec3(clamp((facing + 0.06) / 1.06, 0.0, 1.0)), vec3(0.85, 1.0, 1.12));
	vec3 night = LIGHT_IS_DIRECTIONAL ? night_tint * (0.35 + 0.65 * max(-facing, 0.0)) : vec3(0.0);
	DIFFUSE_LIGHT += (day * ATTENUATION + night) * LIGHT_COLOR * 1.06 / PI;
	if (sun_glint > 0.0) {
		float shine = max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0);
		float glint = 0.55 * pow(shine, 420.0) + 0.035 * pow(shine, 60.0);
		SPECULAR_LIGHT += sun_glint * glint * smoothstep(0.0, 0.2, facing) * ATTENUATION * LIGHT_COLOR * vec3(1.0, 0.97, 0.86);
	}
}

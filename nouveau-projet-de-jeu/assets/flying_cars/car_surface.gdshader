shader_type spatial;
// Every part of a flying car whose look can be changed in the Inspector.

#include "car_settings.gdshaderinc"

const int PAINT = 0;
const int ACCENT = 1;
const int GLOW = 2;
const int ROTOR = 3;
const int LOGO = 4; // on the paint
const int LIT_LOGO = 5; // on a dark plate

uniform int part : hint_enum("Paint", "Accent", "Glow", "Rotor", "Logo", "Lit logo") = 0;
uniform float turns_per_hour : hint_range(0.0, 36000.0, 1.0) = 0.0; // for the rotors. Whole numbers only

// The two approved versions of the Neon logo: dark teal on light paint, cyan light on anything dark.
uniform vec3 logo_teal : source_color = vec3(0.051, 0.373, 0.439);
uniform vec3 logo_light : source_color = vec3(0.208, 0.878, 1.0);

// On which paints is the cyan light easier to read than the dark teal? In full light below a brightness of 0.26,
// in the shade a little above it too, because the light does not get darker there.
bool paint_is_dark(bool srgb) {
	vec3 linear = srgb ? pow(paint_color, vec3(2.2)) : paint_color; // the Compatibility renderer works in sRGB
	// The more metallic the paint, the less of its colour is left: bare metal looks almost black in space.
	return dot(linear, vec3(0.2126, 0.7152, 0.0722)) * (1.0 - paint_metallic) < 0.3;
}

void vertex() {
	if (part == ROTOR && engine_power > 0.0) {
		// Blender stored the centre of each rotor in UV and UV2.x, and its axis (0 = x, 1 = y, 2 = z) in UV2.y.
		vec3 centre = vec3(UV, UV2.x);
		// Godot restarts TIME every hour. A whole number of turns per hour hides that jump.
		float angle = fract(TIME / 3600.0 * round(turns_per_hour)) * TAU;
		angle *= CUSTOM0.z < 0.0 ? -1.0 : 1.0; // the wheels of the left side turn the other way: on the road all four roll forward
		float c = cos(angle);
		float s = sin(angle);
		mat3 turn = mat3(vec3(c, 0.0, -s), vec3(0.0, 1.0, 0.0), vec3(s, 0.0, c));
		if (UV2.y < 0.5) {
			turn = mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, c, s), vec3(0.0, -s, c));
		} else if (UV2.y > 1.5) {
			turn = mat3(vec3(c, s, 0.0), vec3(-s, c, 0.0), vec3(0.0, 0.0, 1.0));
		}
		VERTEX = turn * (VERTEX - centre) + centre;
		NORMAL = turn * NORMAL;
	}
	drive_pose(VERTEX, NORMAL, CUSTOM0);
}

void fragment() {
	if (part == PAINT) {
		ALBEDO = paint_color;
		METALLIC = paint_metallic;
		ROUGHNESS = paint_roughness;
	} else if (part == ACCENT) {
		ALBEDO = accent_color;
		ROUGHNESS = 0.35;
	} else if (part == GLOW) {
		ALBEDO = glow_color * 0.2;
		ROUGHNESS = 0.4;
		EMISSION = mix(glow_color, vec3(1.0), 0.12) * (0.1 + engine_power);
	} else if (part == LIT_LOGO || (part == LOGO && paint_is_dark(OUTPUT_IS_SRGB))) {
		ALBEDO = logo_light * 0.2;
		ROUGHNESS = 0.4;
		EMISSION = logo_light;
	} else if (part == LOGO) {
		ALBEDO = logo_teal;
		ROUGHNESS = 0.4;
	} else {
		ALBEDO = vec3(0.28, 0.31, 0.35);
		METALLIC = 0.6;
		ROUGHNESS = 0.35;
	}
}

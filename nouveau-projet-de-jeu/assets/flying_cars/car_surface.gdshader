shader_type spatial;
// Every part of a flying car whose look can be changed in the Inspector.

#include "car_settings.gdshaderinc"

const int PAINT = 0;
const int ACCENT = 1;
const int GLOW = 2;
const int ROTOR = 3;

uniform int part : hint_enum("Paint", "Accent", "Glow", "Rotor") = 0;
uniform float turns_per_hour : hint_range(0.0, 36000.0, 1.0) = 0.0; // for the rotors. Whole numbers only

void vertex() {
	if (part == ROTOR && engine_power > 0.0) {
		// Blender stored the centre of each rotor in UV and UV2.x, and its axis (0 = x, 1 = y, 2 = z) in UV2.y.
		vec3 centre = vec3(UV, UV2.x);
		// Godot restarts TIME every hour. A whole number of turns per hour hides that jump.
		float angle = fract(TIME / 3600.0 * round(turns_per_hour)) * TAU;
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
	} else {
		ALBEDO = vec3(0.28, 0.31, 0.35);
		METALLIC = 0.6;
		ROUGHNESS = 0.35;
	}
}

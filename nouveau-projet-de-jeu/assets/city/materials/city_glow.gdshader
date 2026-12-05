shader_type spatial;
render_mode unshaded;
// Every lit thing in the city: windows, neon tubes, lamps, beacons. Blender stored the colour in "Paint", the strength in UV.x and the kind of blinking in UV.y.

#include "city_light.gdshaderinc"

uniform float haze : hint_range(0.0, 1.0) = 0.55; // lights pierce the fog better than walls
uniform float power : hint_range(0.0, 4.0) = 1.0;
uniform float white : hint_range(0.0, 1.0) = 0.16; // strong lights are nearly white in the middle

varying vec3 world;
varying flat float blink;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float kind = round(1.0 - UV.y); // the .glb turns v upside down
	float start = fract(sin(dot(NODE_POSITION_WORLD.xz, vec2(12.9898, 78.233))) * 43758.5453); // each copy has its own rhythm
	blink = 1.0;
	if (kind == 1.0) { // beacon: one flash every 2 s
		blink = 0.12 + 0.88 * smoothstep(0.55, 0.9, sin((TIME / 2.0 + start) * TAU));
	} else if (kind == 2.0) { // tired neon tube
		blink = 0.35 + 0.65 * step(0.12, fract(sin(floor((TIME + start * 60.0) * 9.0)) * 43758.5453));
	} else if (kind == 3.0) { // slow breathing, 4 s
		blink = 0.92 + 0.08 * sin((TIME / 4.0) * TAU);
	}
}

void fragment() {
	float strength = UV.x * blink * power;
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * strength + vec3(max(strength - 1.0, 0.0) * white);
	vec4 air = city_haze(CAMERA_POSITION_WORLD, world, haze);
	ALBEDO = mix(ALBEDO, air.rgb, air.a);
}

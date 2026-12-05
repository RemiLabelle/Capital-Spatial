shader_type spatial;
render_mode unshaded;
// Molten metal at the bottom of the shaft. UV is in metres, the metal flows along +V.

#include "city_light.gdshaderinc"

uniform float speed : hint_range(0.0, 4.0) = 0.5; // metres per second

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = UV * 0.22 + vec2(0.0, TIME * speed * 0.22);
	float n = noise(p) * 0.6 + noise(p * 2.7 + 9.0) * 0.28 + noise(p * 6.1 - 4.0) * 0.12;
	float heat = smoothstep(0.30, 0.72, n);
	ALBEDO = mix(vec3(0.16, 0.008, 0.001), vec3(1.0, 0.14, 0.008), smoothstep(0.0, 0.45, heat)) + vec3(1.6, 0.75, 0.14) * smoothstep(0.55, 1.0, heat);
	vec4 air = city_haze(CAMERA_POSITION_WORLD, world, 0.35);
	ALBEDO = mix(ALBEDO, air.rgb, air.a);
}

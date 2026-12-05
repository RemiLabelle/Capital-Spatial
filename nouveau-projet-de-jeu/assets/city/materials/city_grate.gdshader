shader_type spatial;
render_mode cull_disabled;
// Steel grating of the walkways: you see the shaft through it. UV is in metres.

#include "city_light.gdshaderinc"

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Thin bars every 10 cm one way and every 30 cm the other way.
	vec2 size = vec2(0.10, 0.30);
	vec2 bar = vec2(0.032, 0.040);
	vec2 cell = UV / size;
	vec2 to_bar = abs(fract(cell) - 0.5) * size; // distance to the middle of a hole
	vec2 blur = max(fwidth(UV), vec2(0.0005));
	vec2 solid = smoothstep((size - bar) * 0.5 - blur, (size - bar) * 0.5 + blur, to_bar);
	float far = smoothstep(0.02, 0.10, max(blur.x, blur.y)); // from afar the holes are smaller than a pixel: a dark sheet instead of noise
	float cover = mix(max(solid.x, solid.y), 1.0, far);
	if (cover < 0.5) {
		discard;
	}
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * mix(1.0, 0.55, far);
	ROUGHNESS = 0.45;
	METALLIC = 0.4;
	EMISSION = ALBEDO * city_glow_on(world, vec3(0.0, 1.0, 0.0)) + vec3(0.10, 0.011, 0.002) * far;
	vec4 air = city_haze(CAMERA_POSITION_WORLD, world, 1.0);
	ALBEDO *= 1.0 - air.a;
	SPECULAR *= 1.0 - air.a;
	EMISSION = mix(EMISSION, air.rgb, air.a);
}

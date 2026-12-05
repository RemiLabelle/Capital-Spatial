shader_type spatial;
// Every solid thing in the city. The colour of each facet was painted in Blender ("Paint").

#include "city_light.gdshaderinc"

uniform float roughness : hint_range(0.0, 1.0) = 0.7;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float haze : hint_range(0.0, 1.0) = 1.0; // how much the fog hides it. Less for the tower, which must always be seen
uniform float puddles : hint_range(0.0, 1.0) = 0.0; // wet ground: parts of it shine like a mirror

varying vec3 world;
varying vec3 world_normal;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(2.2)); // Blender stored the painted colours, the light needs linear ones
	ROUGHNESS = roughness;
	METALLIC = metallic;
	vec3 normal = normalize(world_normal);
	EMISSION = ALBEDO * city_glow_on(world, normal);
	if (puddles > 0.0 && normal.y > 0.9) {
		float water = smoothstep(0.48, 0.62, noise(world.xz * 0.23) * 0.7 + noise(world.xz * 0.9) * 0.3) * puddles;
		vec3 view = normalize(world - CAMERA_POSITION_WORLD);
		vec3 mirror = reflect(view, normalize(normal + vec3(noise(world.xz * 3.0 + TIME * 0.4) - 0.5, 0.0, noise(world.xz * 3.0 + 40.0 - TIME * 0.3) - 0.5) * 0.05));
		float edge = 0.04 + 0.96 * pow(1.0 - max(-view.y, 0.0), 5.0);
		// The seam of the tower draws a long streak of light on wet ground.
		float side = (world.x + mirror.x / max(-mirror.z, 0.05) * max(world.z - TOWER.z, 0.0)) - TOWER.x;
		vec3 seam = vec3(0.04, 0.75, 1.0) * 1.6 * exp(-side * side / 90.0) * (1.0 - smoothstep(-0.3, 0.0, mirror.z));
		EMISSION += (haze_color(world, mirror) + seam) * edge * mix(0.25, 1.0, water);
		ALBEDO *= 1.0 - 0.5 * water;
		ROUGHNESS = mix(roughness, 0.08, water);
		SPECULAR = 0.0; // the reflections are drawn above, lights without a shadow would only leave grey spots
	}
	vec4 air = city_haze(CAMERA_POSITION_WORLD, world, haze);
	ALBEDO *= 1.0 - air.a;
	SPECULAR *= 1.0 - air.a;
	EMISSION = mix(EMISSION, air.rgb, air.a);
}

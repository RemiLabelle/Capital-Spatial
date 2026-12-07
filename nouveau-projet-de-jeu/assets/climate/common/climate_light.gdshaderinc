// The flat Lambert of the climate effects' meshes, the preview's: the Compatibility renderer crushes faint light in
// 3D, so the meshes are unshaded and light themselves from the sun's direction, the event's ambient and the mood's
// light factor (ClimateEffect sends all three).
#ifndef CLIMATE_LIGHT
#define CLIMATE_LIGHT

uniform vec3 sun_dir; // toward the sun, in the root's frame, of length 1
uniform float ambient; // the share of its colour a face turned from the sun keeps
uniform float light; // the mood's light factor: 1 in plain weather, lower when the sky darkens

// `base` on a face whose unit normal (in the root's frame) is `normal`, lit by the sun and the mood. Its `emissive`
// share shines whatever the light, as in the preview.
vec3 climate_lit(vec3 base, vec3 normal, float emissive) {
	float sunlit = max(dot(normal, sun_dir), 0.0);
	return mix(base * (ambient + (1.0 - ambient) * sunlit) * light, base, emissive);
}

#endif

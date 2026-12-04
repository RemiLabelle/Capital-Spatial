shader_type spatial;
render_mode cull_disabled;
// Surface of every character. The colour of each facet was painted in Blender ("Color").

uniform float roughness : hint_range(0.0, 1.0) = 0.78;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float glow : hint_range(0.0, 4.0) = 0.0; // for the lamps and the badges: they shine in their own colour

void vertex() {
	// The .glb stores the colours as linear light. Back to the colours that were painted:
	if (OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(1.055 * pow(COLOR.rgb, vec3(1.0 / 2.4)) - 0.055, COLOR.rgb * 12.92, lessThan(COLOR.rgb, vec3(0.0031308)));
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	EMISSION = COLOR.rgb * glow;
}

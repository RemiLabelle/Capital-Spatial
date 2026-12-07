shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// One cone of the Titan's exhaust flame (TitanThrust.cs): length 1 on its Y axis, 0 at the nozzle and 1 at the tip,
// scaled by TitanThrust to the flame's length. Added light, no lighting, the blue of the flying cars' jets.

/** Colour of this cone: the cars' glow_color (0.21, 0.88, 1.0) for the outer cone, nearly white for the core. */
uniform vec3 tint : source_color = vec3(0.21, 0.88, 1.0);
uniform float strength : hint_range(0.0, 4.0) = 1.6;
/** How fast the flame fades along its length: higher = shorter bright part. */
uniform float falloff : hint_range(0.2, 4.0) = 1.6;
/** 0 = out, 1 = full thrust. TitanThrust sets it with the Length. */
instance uniform float power : hint_range(0.0, 1.0) = 0.0;

varying float along;
varying float seed;

void vertex() {
	along = clamp(VERTEX.y + 0.5, 0.0, 1.0); // the mesh is a cone one unit long, centred on its origin
	seed = MODEL_MATRIX[3].x * 3.1 + MODEL_MATRIX[3].z * 1.7; // each engine flickers out of step with the others
}

void fragment() {
	// A cone seen along its skin is thin: the middle of its width, where the normal faces us, is the brightest.
	float edge = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float flicker = 0.9 + 0.1 * sin(TIME * 53.0 + along * 11.0) * sin(TIME * 31.0 + seed);
	float fade = pow(1.0 - along, falloff) * smoothstep(0.0, 0.08, along + 0.08);
	float body = mix(0.45, 1.0, power); // a low flame is dimmer too
	ALBEDO = tint * strength * body * flicker * fade * smoothstep(0.0, 0.8, edge);
}

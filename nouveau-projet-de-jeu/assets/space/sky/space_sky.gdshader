shader_type sky;

// SPACE SKY
// 1. The picture: stars, nebulae and galaxies, painted all around the player (360 degrees).
// 2. The sun: a disc drawn where the light of the first DirectionalLight3D comes from.
//    Turn the DirectionalLight3D and the sun moves with it.

uniform sampler2D panorama : source_color, filter_linear, repeat_enable;
uniform float sky_brightness : hint_range(0.0, 2.0) = 1.0;

group_uniforms sun;
uniform float sun_size_degrees : hint_range(0.0, 10.0) = 2.5;
uniform vec3 sun_color : source_color = vec3(1.0, 0.88, 0.66);
uniform float sun_halo : hint_range(0.0, 2.0) = 1.0;

// Prepares a colour for the screen.
vec3 to_screen(vec3 color, vec2 pixel) {
	// A very fine grain hides the steps you could see in dark gradients. It is smaller than half
	// a step of the screen, so pure black stays pure black.
	// (The engine's "use_debanding" does this too, but it also puts grain on the black.)
	float grain = fract(52.983 * fract(dot(pixel, vec2(0.06711, 0.00584)))) - 0.5;
	color = max(color + 0.96 * grain / 255.0, 0.0);
	// The Compatibility renderer shows very dark colours too dark, and the first seven steps not at all.
	// This small boost cancels that. It is exactly big enough to keep 0 at 0.
	return color + 0.0270 * exp(-10.0 * color);
}

void sky() {
	// EYEDIR is the direction of this pixel. Turn it into a position on the picture.
	// Left edge of the picture = -Z, centre = +Z. Top = straight up, bottom = straight down.
	vec2 uv = vec2(atan(EYEDIR.x, -EYEDIR.z) / TAU, acos(clamp(EYEDIR.y, -1.0, 1.0)) / PI);
	vec3 color = textureLod(panorama, uv, 0.0).rgb * sky_brightness;

	if (LIGHT0_ENABLED) {
		float radius = max(sun_size_degrees * 0.5, 0.001);
		float angle = degrees(acos(clamp(dot(EYEDIR, LIGHT0_DIRECTION), -1.0, 1.0)));
		// Distance from the edge of the disc, counted in sun radii.
		float outside = max(angle - radius, 0.0) / radius;
		if (outside < 9.0) {
			// The glow is as bright as the disc at its edge and completely gone at 9 radii, so space stays black.
			float fade = 1.0 - outside / 9.0;
			float glow = fade * fade / (1.0 + 1.3 * outside * outside);
			// Two thin rays that cross in the sun, like the ones on the brightest stars.
			vec3 side = normalize(cross(LIGHT0_DIRECTION, vec3(0.001, 1.0, 0.002)));
			vec3 top = cross(side, LIGHT0_DIRECTION);
			vec2 from_center = abs(vec2(dot(EYEDIR, side), dot(EYEDIR, top))) / radians(radius);
			float rays = exp(-dot(from_center, vec2(8.0, 0.6))) + exp(-dot(from_center, vec2(0.6, 8.0)));
			// They start softly at the edge of the disc, so the sun stays round.
			glow += 0.6 * rays * fade * fade * smoothstep(0.0, 2.0, outside);
			// The glare hides the small stars around the sun.
			color *= smoothstep(0.5, 5.0, outside);
			// Almost white next to the disc, golden further out.
			color += mix(sqrt(sun_color), sun_color * sun_color, min(outside * 0.6, 1.0)) * glow * sun_halo;
			// The disc itself: white, with a soft edge.
			color = mix(color, vec3(1.0, 1.0, 0.97), 1.0 - smoothstep(0.75, 1.1, angle / radius));
		}
	}

	COLOR = to_screen(min(color, vec3(1.0)), FRAGCOORD.xy);
}

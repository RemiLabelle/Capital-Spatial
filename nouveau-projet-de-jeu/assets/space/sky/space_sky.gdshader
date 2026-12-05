shader_type sky;

// SPACE SKY
// 1. The picture: stars, nebulae and galaxies, painted all around the player (360 degrees).
//    Its stars twinkle; the clouds of light around them stay still.
// 2. Added stars with cross rays, like the bright stars of the picture, that slowly pulse.
// 3. Shooting stars, now and then, wherever the player looks.
// 4. The sun: a disc drawn where the light of the first DirectionalLight3D comes from.
//    Turn the DirectionalLight3D and the sun moves with it.
// Everything that moves makes a whole number of turns per hour: Godot restarts TIME every hour, and this hides the jump.

uniform sampler2D panorama : source_color, filter_linear, repeat_enable;
uniform float sky_brightness : hint_range(0.0, 2.0) = 1.0;

group_uniforms twinkle;
uniform float twinkle : hint_range(0.0, 1.0) = 0.0; // how much the stars of the picture change. 0 = still

group_uniforms pulsing_stars;
uniform float pulsing_stars : hint_range(0.0, 1.0) = 0.0; // part of the 10-degree squares of the sky that hold one
uniform float pulsing_brightness : hint_range(0.0, 2.0) = 1.0;
uniform float pulsing_rays : hint_range(0.0, 2.0) = 1.0; // length of their rays

group_uniforms shooting_stars;
uniform float shooting_stars_per_hour : hint_range(0.0, 600.0, 1.0) = 0.0; // in each of the 6 sectors around the player
uniform float shooting_star_seconds : hint_range(0.2, 3.0) = 0.7;
uniform float shooting_star_tail_degrees : hint_range(1.0, 40.0) = 9.0;
uniform float shooting_star_brightness : hint_range(0.0, 2.0) = 0.8;
uniform vec3 shooting_star_tail_color : source_color = vec3(0.65, 0.82, 1.0);

group_uniforms sun;
uniform float sun_size_degrees : hint_range(0.0, 10.0) = 2.5;
uniform vec3 sun_color : source_color = vec3(1.0, 0.88, 0.66);
uniform float sun_halo : hint_range(0.0, 2.0) = 1.0;

// A number from 0 to 1 for three whole numbers. Made of whole-number steps only, so every graphics card gives the same sky.
float random(uint a, uint b, uint salt) {
	uint x = a + 2654435769u * (b + 1u) + 805459861u * (salt + 1u);
	x ^= x >> 16u; x *= 0x7feb352du; x ^= x >> 15u; x *= 0x846ca68bu; x ^= x >> 16u;
	return float(x >> 8u) / 16777216.0;
}

// Random values that change smoothly from place to place (one new value per unit of p).
float smooth_random(vec3 p, uint salt) {
	vec3 corner = floor(p);
	vec3 f = p - corner;
	f = f * f * (3.0 - 2.0 * f);
	float sum = 0.0;
	for (int i = 0; i < 8; i++) {
		vec3 o = vec3(float(i & 1), float((i >> 1) & 1), float(i >> 2));
		uvec3 k = uvec3(ivec3(corner + o) + 4096);
		vec3 w = mix(1.0 - f, f, o);
		sum += w.x * w.y * w.z * random(k.x + k.y * 8192u, k.z, salt);
	}
	return sum;
}

// From 0 to 1 and back, a whole number of times per hour.
float hourly_wave(float times_per_hour, float phase, float time) {
	return 0.5 + 0.5 * sin(TAU * (fract(time / 3600.0 * round(times_per_hour)) + phase));
}

// How bright a thin light is at this distance from its middle (all in degrees): 1 in the middle, for a soft
// width of "width". A light thinner than a pixel would fall between the pixels and flicker: it is spread
// over one pixel instead, and dimmed by as much, so it keeps the same amount of light.
float thin_light(float distance, float width, float pixel) {
	float drawn = max(width, pixel * 0.6);
	return width / drawn * exp(-distance * distance / (2.0 * drawn * drawn));
}

// The same for a line: like thin_light, but sharper sideways, as the rays of the painted stars.
float thin_line(float distance, float width, float pixel) {
	float drawn = max(width, pixel * 0.6);
	return width / drawn * exp(-abs(distance) / drawn);
}

// The picture, with its stars twinkling. A star is what stands out from the darkest of its four
// neighbours 7 pixels away; only that part changes, so the clouds of light stay still.
vec3 twinkling_picture(vec2 uv, vec3 dir, float time) {
	vec3 color = textureLod(panorama, uv, 0.0).rgb;
	if (twinkle <= 0.0) {
		return color;
	}
	vec2 step_uv = vec2(7.0 / float(textureSize(panorama, 0).x) / max(sin(uv.y * PI), 0.1), 7.0 / float(textureSize(panorama, 0).y));
	vec3 clouds = color;
	clouds = min(clouds, textureLod(panorama, uv + step_uv, 0.0).rgb);
	clouds = min(clouds, textureLod(panorama, uv - step_uv, 0.0).rgb);
	clouds = min(clouds, textureLod(panorama, uv + step_uv * vec2(1.0, -1.0), 0.0).rgb);
	clouds = min(clouds, textureLod(panorama, uv + step_uv * vec2(-1.0, 1.0), 0.0).rgb);
	vec3 star = color - clouds;
	if (max(star.r, max(star.g, star.b)) < 0.01) {
		return color;
	}
	// Two waves with their own phase for each star (the phases change faster than from one star to the next)
	float wave = hourly_wave(900.0, 5.0 * smooth_random(dir * 70.0, 1u), time) * hourly_wave(1310.0, 5.0 * smooth_random(dir * 70.0, 2u), time);
	float how_much = twinkle * mix(0.35, 1.0, smoothstep(0.35, 0.7, smooth_random(dir * 90.0, 3u))); // some stars hardly change
	return clouds + star * mix(1.0, 0.25 + 2.4 * wave, how_much);
}

// The sky is cut into squares of 10 by 10 degrees; some of them hold one pulsing star, away from the edges.
vec3 pulsing_star(vec3 dir, float time, float pixel) {
	const float SQUARE = PI / 18.0;
	float band = clamp(floor((asin(clamp(dir.y, -1.0, 1.0)) + PI * 0.5) / SQUARE), 0.0, 17.0);
	float squares = max(round(cos((band + 0.5) * SQUARE - PI * 0.5) * 36.0), 1.0); // fewer squares near the poles
	float square = min(floor((atan(dir.x, -dir.z) / TAU + 0.5) * squares), squares - 1.0);
	uint id = uint(band) * 64u + uint(square);
	if (random(id, 0u, 9u) > pulsing_stars) {
		return vec3(0.0);
	}
	float lat = (band + 0.32 + 0.36 * random(id, 1u, 9u)) * SQUARE - PI * 0.5;
	float lon = ((square + 0.32 + 0.36 * random(id, 2u, 9u)) / squares - 0.5) * TAU;
	vec3 center = vec3(sin(lon) * cos(lat), sin(lat), -cos(lon) * cos(lat));
	vec3 east = vec3(cos(lon), 0.0, sin(lon));
	vec3 north = cross(east, center);
	vec2 d = abs(degrees(vec2(dot(dir, east), dot(dir, north)))); // degrees from the star, sideways and up
	if (dot(dir, center) < 0.5 || max(d.x, d.y) > 3.2) {
		return vec3(0.0);
	}
	float size = mix(0.45, 1.0, random(id, 3u, 9u) * random(id, 3u, 9u)); // mostly small ones
	float p = hourly_wave(mix(420.0, 900.0, random(id, 4u, 9u)), random(id, 5u, 9u), time); // once in 4 to 8.5 s
	p = p * p * (3.0 - 2.0 * p);
	float hue = random(id, 6u, 9u);
	vec3 tint = hue < 0.4 ? vec3(0.42, 0.66, 1.0) : (hue < 0.7 ? vec3(1.0, 0.95, 0.88) : vec3(1.0, 0.70, 0.34)); // blue, white or gold
	float r = length(d);
	float core = thin_light(r, sqrt(0.00375 * size * (0.6 + 0.6 * p)), pixel);
	float halo = 0.30 * exp(-r / (0.22 * size * (0.5 + 0.9 * p)));
	float ray = (0.35 + p) * size * pulsing_rays * 0.42;
	float rays = 0.55 * (exp(-d.x / ray) * thin_line(d.y, 0.035, pixel) + exp(-d.y / ray) * thin_line(d.x, 0.035, pixel));
	float fade = 1.0 - smoothstep(2.2, 3.1, max(d.x, d.y)); // nothing reaches the edge of the square
	return pulsing_brightness * (vec3(core * (0.35 + 1.3 * p)) + tint * (halo + rays) * (0.15 + 0.95 * p)) * fade;
}

// One shooting star of a sector. It starts 14 to 34 degrees above or below the horizon and falls towards it.
// turn = which one of the hour; age = seconds since it started.
vec3 shooting_star(vec3 dir, uint sector, uint turn, float age, float pixel) {
	float seconds = shooting_star_seconds * mix(0.8, 1.25, random(turn, sector, 21u));
	if (age > seconds * 1.6) {
		return vec3(0.0);
	}
	float lon = (float(sector) + random(turn, sector, 22u)) / 6.0 * TAU;
	float side = random(turn, sector, 24u) < 0.5 ? 1.0 : -1.0;
	float lat = side * radians(mix(14.0, 34.0, random(turn, sector, 25u)));
	vec3 from = vec3(sin(lon) * cos(lat), sin(lat), -cos(lon) * cos(lat));
	vec3 east = vec3(cos(lon), 0.0, sin(lon));
	vec3 north = cross(east, from);
	float slope = radians(mix(4.0, 34.0, random(turn, sector, 26u)));
	float left = random(turn, sector, 27u) < 0.5 ? -1.0 : 1.0;
	vec3 heading = normalize(east * left * cos(slope) - north * side * sin(slope));
	float across = degrees(asin(clamp(dot(dir, cross(from, heading)), -1.0, 1.0)));
	float along = degrees(atan(dot(dir, heading), dot(dir, from)));
	float head = shooting_star_tail_degrees * 1.9 * mix(0.8, 1.2, random(turn, sector, 28u)) * min(age / seconds, 1.0);
	float behind = head - along; // degrees behind the head
	if (abs(across) > 1.2 || behind < -0.8 || along < -0.5) {
		return vec3(0.0);
	}
	float q = clamp(behind / (shooting_star_tail_degrees * min(age / (seconds * 0.35), 1.0)), 0.0, 1.0); // 0 at the head, 1 at the end of the tail
	float tail = step(0.0, behind) * pow(1.0 - q, 2.2);
	float width = mix(0.055, 0.02, q);
	float line = thin_light(across, width, pixel) + 0.10 * exp(-abs(across) / 0.16);
	float head_light = 1.4 * thin_light(length(vec2(across, behind)), 0.077, pixel) * (1.0 - smoothstep(0.75, 1.0, age / seconds));
	float life = smoothstep(0.0, 0.25, age / seconds) * (1.0 - smoothstep(0.8, 1.6, age / seconds));
	float power = mix(0.6, 1.0, random(turn, sector, 29u)) * life * shooting_star_brightness;
	return power * (tail * line * mix(vec3(1.0), shooting_star_tail_color, min(q * 3.0, 1.0)) + vec3(head_light));
}

// Each of the 6 sectors around the player gets shooting_stars_per_hour of them, at random moments.
vec3 shooting_stars(vec3 dir, float time, float pixel) {
	float per_hour = round(shooting_stars_per_hour);
	float interval = 3600.0 / per_hour;
	vec3 sum = vec3(0.0);
	for (uint sector = 0u; sector < 6u; sector++) {
		float t = mod(time / interval + float(sector) * 0.382, per_hour); // the sectors do not take turns in step
		uint turn = uint(floor(t));
		float age = (fract(t) - 0.1 - 0.6 * random(turn, sector, 30u)) * interval;
		if (age >= 0.0) {
			sum += shooting_star(dir, sector, turn, age, pixel);
		}
	}
	return sum;
}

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
	float pixel = degrees(length(fwidth(EYEDIR))) * 0.7071; // how many degrees of sky one pixel shows
	vec3 color = twinkling_picture(uv, EYEDIR, TIME) * sky_brightness;
	if (pulsing_stars > 0.0) {
		color += pulsing_star(EYEDIR, TIME, pixel);
	}
	if (shooting_stars_per_hour >= 1.0) {
		color += shooting_stars(EYEDIR, TIME, pixel);
	}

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

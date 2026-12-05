// The haze and the big coloured lights of Neon's city. Every city shader uses them, so the sky, the fog and the walls always agree.
// Positions are world positions in neon_city.tscn. Move the tower or the telescreen there = change them here too.

const vec3 TOWER = vec3(46.0, 200.0, -402.0); // middle of the light seam of the Neon tower
const vec3 TELESCREEN = vec3(-125.0, 119.0, -196.0); // middle of the giant pink screen

const vec3 ZENITH = vec3(0.012, 0.085, 0.125);
const vec3 HORIZON = vec3(0.016, 0.240, 0.320);
const vec3 EMBER = vec3(0.80, 0.085, 0.014); // air of the foundry shaft, lit by the molten metal
const vec3 CYAN_AIR = vec3(0.004, 0.400, 0.520);
const vec3 PINK_AIR = vec3(0.330, 0.012, 0.230);

/** Soft random pattern between 0 and 1, about one blob per unit. */
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7)), dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7)), dot(i + vec2(1.0, 1.0), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

/** Colour of the air seen from a point, in one direction. The sky is this, and far things fade into it. */
vec3 haze_color(vec3 from, vec3 dir) {
	vec3 air = mix(HORIZON, ZENITH, smoothstep(0.0, 0.70, abs(dir.y)));
	vec3 to_tower = normalize(vec3(TOWER.x, clamp(from.y + dir.y * 400.0, 0.0, 360.0), TOWER.z) - from); // the seam is a line, not a point
	air += CYAN_AIR * pow(max(dot(dir, to_tower), 0.0), 7.0);
	air += PINK_AIR * pow(max(dot(dir, normalize(TELESCREEN - from)), 0.0), 12.0);
	return air;
}

/** How much a place belongs to the foundry shaft: 1 at the bottom of the west side, 0 up in the streets and on the east side. */
float shaft(vec3 point) {
	return (1.0 - smoothstep(-62.0, 14.0, point.y)) * (1.0 - smoothstep(10.0, 150.0, point.x)) * smoothstep(-480.0, -380.0, point.z);
}

/** Fog for a pixel: rgb = colour of the air, a = how much of it hides the pixel.
 * The shaders mix it in themselves: FOG comes out too bright in Godot's Compatibility renderer. */
vec4 city_haze(vec3 from, vec3 point, float amount) {
	vec3 ray = point - from;
	float far = length(ray);
	float hidden = 1.0 - exp(-pow(far / 560.0, 1.5));
	float low = shaft(point);
	float dust = 0.80 * low * smoothstep(0.0, 70.0, far); // the shaft is full of glowing dust
	float mist = 0.55 * (1.0 - smoothstep(-70.0, 0.0, point.y)) * smoothstep(0.0, 200.0, far); // the rest of the depths is full of blue mist
	vec3 air = mix(haze_color(from, ray / max(far, 0.001)), EMBER, low * exp(-far / 700.0));
	return vec4(air, (1.0 - (1.0 - hidden) * (1.0 - dust) * (1.0 - mist)) * amount);
}

/** Light of the molten shaft, of the tower and of the telescreen on a wall. Cheaper than real lights and without Godot's limit of 8 lights per object. */
vec3 city_glow_on(vec3 point, vec3 normal) {
	vec3 light = vec3(1.0, 0.085, 0.012) * 14.0 * shaft(point) * (0.55 + 0.45 * max(-normal.y, 0.0) + 0.35 * (1.0 - abs(normal.y)));
	vec3 to_tower = vec3(TOWER.x, clamp(point.y + 20.0, 5.0, 360.0), TOWER.z) - point;
	float d = length(to_tower);
	light += vec3(0.01, 0.62, 0.95) * max(dot(normal, to_tower / d) * 0.7 + 0.3, 0.0) * 7.0 / (1.0 + d * d / 34000.0);
	vec3 to_screen = TELESCREEN - point;
	d = length(to_screen);
	light += vec3(1.0, 0.06, 0.45) * max(dot(normal, to_screen / d) * 0.8 + 0.2, 0.0) * 6.0 / (1.0 + d * d / 14000.0);
	return light;
}

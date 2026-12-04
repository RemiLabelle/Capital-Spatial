shader_type spatial;
render_mode blend_add, cull_front, depth_draw_never, shadows_disabled, ambient_light_disabled, specular_disabled;
// "Golden evening": the air around Eve shows what time it is there. Blue by day, gold where the sun goes down, dark at night.
// It follows the DirectionalLight3D by itself. Sizes are in metres; they follow along when the planet is scaled.
// It is drawn on the BACK of a sphere: islands, clouds and ships in front of that back stay crisp, and it keeps working when the camera is inside the air.

group_uniforms colours;
uniform vec3 day_color : source_color = vec3(0.23, 0.53, 1.0);
uniform vec3 pale_color : source_color = vec3(1.0, 0.80, 0.76); // between blue and gold: a light peach, so that the mix never turns green or grey
uniform vec3 gold_color : source_color = vec3(1.0, 0.78, 0.45);
uniform vec3 rose_color : source_color = vec3(1.0, 0.64, 0.42); // the last light before night. Not redder than this: red means alert
uniform vec3 faint_color : source_color = vec3(1.0, 0.62, 0.50); // the warm side where it thins out

group_uniforms look;
uniform float strength : hint_range(0.0, 1.5) = 0.85; // how bright the air is
uniform float thinning : hint_range(1.0, 6.0) = 2.3; // how fast it thins out with height: more = a thinner band around the planet
uniform float evening_size : hint_range(0.2, 1.0) = 0.68; // how far the warm colours reach into the day side
uniform float against_sun : hint_range(0.0, 6.0) = 3.0; // the lit crescent, seen from the night side

group_uniforms size;
uniform float planet_radius = 30.0;
uniform float air_radius = 47.0; // no air above this; the mesh must be a little bigger. It ends before the 50 m where the player enters the atmosphere

varying vec3 center;

void fragment() {
	center = (VIEW_MATRIX * vec4(NODE_POSITION_WORLD, 1.0)).xyz / length(MODEL_MATRIX[0].xyz); // divided by the planet's scale, so that the air grows and shrinks with it
	ALBEDO = vec3(1.0);
	ROUGHNESS = 1.0;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		// the part of this line of sight that goes through the air
		vec3 ray = -VIEW;
		float along = dot(center, ray);
		float miss2 = dot(center, center) - along * along;
		float half_path = sqrt(max(air_radius * air_radius - miss2, 0.0));
		float from = max(along - half_path, 0.0);
		float to = max(along + half_path, 0.0);

		float lit_air = 0.0;
		float sun = 0.0; // average height of the sun above the horizon there: 1 = noon, 0 = sunset
		for (int i = 0; i < 8; i++) {
			vec3 p = ray * mix(from, to, (float(i) + 0.5) / 8.0) - center;
			float r = length(p);
			float sun_here = dot(p / r, LIGHT);
			float air = pow(clamp(1.0 - (r - planet_radius) / (air_radius - planet_radius), 0.0, 1.0), thinning);
			air *= smoothstep(-0.16, 0.08, sun_here);
			lit_air += air;
			sun += air * sun_here;
		}
		sun /= max(lit_air, 0.0001);

		// 1.0 = the longest possible path through full air
		float amount = lit_air / 8.0 * (to - from) / (2.0 * sqrt(air_radius * air_radius - planet_radius * planet_radius));
		amount *= 2.0 * strength * (1.0 + against_sun * pow(max(dot(ray, LIGHT), 0.0), 20.0));

		// one colour per line of sight, picked from the average: adding blue light and gold light together would give grey
		float day = sun / evening_size;
		vec3 hue = mix(rose_color, gold_color, smoothstep(0.1, 0.42, day));
		hue = mix(hue, pale_color, smoothstep(0.46, 0.68, day));
		hue = mix(faint_color, hue, smoothstep(0.04, 0.5, amount));
		hue = mix(hue, day_color, smoothstep(0.54, 0.80, day));

		float noise = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) - 0.5; // hides steps in the faint gradient
		vec3 glow = pow(hue, vec3(1.0 / 2.2)) * amount + noise / 255.0 * step(0.0005, amount); // the light we want to add on the screen
		DIFFUSE_LIGHT += pow(max(glow, 0.0), vec3(2.2)) * LIGHT_COLOR / PI; // 2.2: the renderer brightens dark light, this cancels it
	}
}

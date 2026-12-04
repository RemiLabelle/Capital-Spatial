shader_type spatial;
render_mode unshaded;
// Things on Adam that shine by themselves (lava). The colour of each facet was painted in Blender ("Paint").

uniform float strength : hint_range(0.0, 4.0) = 1.0; // how bright it shines
uniform float pulse : hint_range(0.0, 1.0) = 0.15; // how much it breathes

void fragment() {
	vec3 paint = mix(1.055 * pow(COLOR.rgb, vec3(1.0 / 2.4)) - 0.055, COLOR.rgb * 12.92, lessThan(COLOR.rgb, vec3(0.0031308)));
	ALBEDO = paint * strength * (1.0 - pulse * (0.5 + 0.5 * sin(TIME * TAU / 6.0))); // 6 s: a whole number of times per hour, so the hourly restart of TIME does not show
}

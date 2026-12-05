shader_type spatial;
render_mode unshaded;
// Telescreens, posters and advertising panels: a picture that shines, with the lines of an old screen.

#include "city_light.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float power : hint_range(0.0, 4.0) = 1.3;
uniform float lines : hint_range(0.0, 400.0, 1.0) = 0.0; // number of dark lines from top to bottom. 0 = plain poster
uniform float haze : hint_range(0.0, 1.0) = 0.4;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 light = texture(picture, UV).rgb * power;
	if (lines > 0.0) {
		float line = 0.5 + 0.5 * cos(UV.y * lines * TAU);
		light *= 1.0 - 0.22 * line * (1.0 - smoothstep(0.2, 0.6, fwidth(UV.y) * lines)); // too far away to see the lines: leave them out
		light *= 1.0 + 0.10 * smoothstep(0.92, 1.0, 1.0 - abs(fract(UV.y - TIME / 8.0) - 0.5) * 2.0); // a bright band that slides down every 8 s
		light *= 0.97 + 0.03 * sin(TIME * TAU * 7.0);
	}
	ALBEDO = light;
	vec4 air = city_haze(CAMERA_POSITION_WORLD, world, haze);
	ALBEDO = mix(ALBEDO, air.rgb, air.a);
}

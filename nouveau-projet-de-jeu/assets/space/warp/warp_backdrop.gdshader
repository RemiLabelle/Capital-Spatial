shader_type canvas_item;
// The black behind the time warp. Its alpha is how much of the warp is left, so the host's
// default blend shows what is behind through the fade.
render_mode blend_premul_alpha, unshaded;

uniform float opacity;

void fragment() {
	COLOR = vec4(vec3(0.0), opacity);
}

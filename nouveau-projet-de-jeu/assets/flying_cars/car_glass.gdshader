shader_type spatial;
render_mode diffuse_burley; // the shading of a StandardMaterial3D, which these parts were until they had to turn with the wheels
// The windows of a flying car. A shader of their own because they let light through: any shader that sets ALPHA
// makes Godot draw all its parts as see-through. They ride the springs with the rest of the body.

#include "car_settings.gdshaderinc"

uniform vec4 color : source_color = vec4(0.039, 0.067, 0.094, 0.62); // alpha: 0 = clear, 1 = opaque
uniform float roughness : hint_range(0.0, 1.0) = 0.06;
uniform float specular : hint_range(0.0, 1.0) = 0.8; // how strongly it mirrors the sky

void vertex() {
	drive_pose(VERTEX, NORMAL, CUSTOM0);
}

void fragment() {
	ALBEDO = color.rgb;
	ALPHA = color.a;
	ROUGHNESS = roughness;
	SPECULAR = specular;
}

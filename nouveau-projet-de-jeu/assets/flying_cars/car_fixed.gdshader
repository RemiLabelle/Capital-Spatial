shader_type spatial;
render_mode diffuse_burley; // the shading of a StandardMaterial3D, which these parts were until they had to turn with the wheels
// The parts of a flying car whose look stays as it is: trim, bare metal, dark parts, head and tail lights.
// Their colours live in their materials. Like every other part, they turn with the wheels and ride the springs.

#include "car_settings.gdshaderinc"

uniform vec3 color : source_color = vec3(1.0);
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float roughness : hint_range(0.0, 1.0) = 1.0;
uniform vec3 emission : source_color = vec3(0.0); // light of its own, for the head and tail lights
uniform float emission_energy : hint_range(0.0, 16.0) = 1.0;

void vertex() {
	drive_pose(VERTEX, NORMAL, CUSTOM0);
}

void fragment() {
	ALBEDO = color;
	METALLIC = metallic;
	ROUGHNESS = roughness;
	EMISSION = emission * emission_energy;
}

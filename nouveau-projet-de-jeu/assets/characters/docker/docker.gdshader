shader_type spatial;
// The one material of the two Dockers: each of them is drawn in a single call.
// Godot shows the four settings below in the Inspector of each Docker, under "Instance Shader Parameters":
// two copies can have different colours without a new model or a new material.
// The colours they start with are in docker_import.gd.
//
// The Compatibility renderer has room for 256 objects with their own settings, the flying cars included,
// even when they are hidden. The next ones turn black: free the Dockers you no longer need.

/** Colour of the work clothes and of the helmet. */
instance uniform vec3 suit_color : source_color, instance_index(0) = vec3(1.0);
instance uniform vec3 skin_color : source_color, instance_index(1) = vec3(1.0);
instance uniform vec3 hair_color : source_color, instance_index(2) = vec3(1.0);
/** Colour of the lamps. The cyan of Neon to start with. */
instance uniform vec3 light_color : source_color, instance_index(3) = vec3(1.0);

uniform vec3 dark_color : source_color = vec3(0.149, 0.169, 0.204); // boots, gloves, joints
uniform vec3 frame_color : source_color = vec3(0.518, 0.573, 0.627); // metal of the exoskeleton
uniform vec3 stripe_color : source_color = vec3(0.914, 0.929, 0.937);

// In Blender every face points at one square of a small palette, in this order. The 8th square is free.
// Only the position of the square counts here: change the colours in Godot, not in Blender.
const int SUIT = 0;
const int DARK = 1;
const int FRAME = 2;
const int SKIN = 3;
const int HAIR = 4;
const int LAMP = 5;
const int STRIPE = 6;

void fragment() {
	int part = int(UV.x * 8.0);
	ROUGHNESS = 0.75;
	if (part == SUIT) {
		ALBEDO = suit_color;
	} else if (part == DARK) {
		ALBEDO = dark_color;
	} else if (part == FRAME) {
		ALBEDO = frame_color;
		METALLIC = 0.3;
		ROUGHNESS = 0.5;
	} else if (part == SKIN) {
		ALBEDO = skin_color;
	} else if (part == HAIR) {
		ALBEDO = hair_color;
	} else if (part == LAMP) {
		ALBEDO = light_color * 0.2;
		EMISSION = light_color;
	} else if (part == STRIPE) {
		ALBEDO = stripe_color;
	}
}

// The settings of one car. Godot shows them in the Inspector of each car, under "Instance Shader Parameters":
// two copies of the same car can have different colours without a new model or a new material.

/** Colour of the body. White to start with. */
instance uniform vec3 paint_color : source_color, instance_index(0) = vec3(0.93, 0.945, 0.955);
/** 0 = plain paint, 1 = bare metal. */
instance uniform float paint_metallic : hint_range(0.0, 1.0), instance_index(1) = 0.0;
/** 0 = mirror, 1 = matte. */
instance uniform float paint_roughness : hint_range(0.0, 1.0), instance_index(2) = 0.3;
/** Colour of the stripes and small parts. The cyan of Neon to start with. */
instance uniform vec3 accent_color : source_color, instance_index(3) = vec3(0.07, 0.70, 0.82);
/** Colour of the engines, light lines and screens. */
instance uniform vec3 glow_color : source_color, instance_index(4) = vec3(0.21, 0.88, 1.0);
/** 1 = engines on: the jets glow and the rotors spin (on the road, the wheels of the small and sport car roll). 0 = engines off, as on a parked car: no jets, the rotors stand still. FlyingCarModes leaves it as it is: to lift a parked car, set it to 1 too. */
instance uniform float engine_power : hint_range(0.0, 1.0), instance_index(5) = 1.0;
/** Small and sport car: 0 = hover, the wheels lie flat and lift the car. 1 = drive, they stand on the road; for a parked car, set engine_power to 0 too, or its wheels roll. In the game, FlyingCarModes.to_drive(car) and to_hover(car) move it. */
instance uniform float drive_mode : hint_range(0.0, 1.0), instance_index(6) = 0.0;
/** How far the body sinks on its springs (m), how much its nose goes down and its right side (m per m); it shows from drive_mode 0.8 up. The car's animations move it (the landing after FlyingCarModes.to_drive(car)): leave it at 0, as the next turn of the wheels sets it back to 0 at once. */
instance uniform vec3 suspension : instance_index(7) = vec3(0.0);

// How a change of mode unfolds: the wheels turn between 0.1 and 1.0 of drive_mode. The beams under them go out between 0.0 and 0.55, while the wheels
// begin to turn, and come back the same way when the car lifts off. The springs show from 0.8 up: a landing cut short by a lift-off settles while the
// wheels turn back, and fades out over the last fifth of the turn. FlyingCarModes.SPRINGS_SHOW holds the same 0.8.
float wheel_turn(float mode) { return smoothstep(0.1, 1.0, mode); }
float lift_beam(float mode) { return 1.0 - smoothstep(0.0, 0.55, mode); }
float springs_shown(float mode) { return smoothstep(0.8, 1.0, mode); }

// Blender stored in CUSTOM0, for each corner: xy = the middle of the turn of its wheel, z = its angle in drive mode (0 if it does not turn), w = 1 for
// what stays on the road when the body moves on its springs: the wheels, and the parts of their suspension that do not turn. The body has z = 0 and
// w = 0. The turn goes round the long axis of the car.
void drive_pose(inout vec3 v, inout vec3 n, vec4 pivot) {
	float a = pivot.z * wheel_turn(drive_mode);
	if (a != 0.0) {
		mat2 turn = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
		v.xy = turn * (v.xy - pivot.xy) + pivot.xy;
		n.xy = turn * n.xy;
	}
	float sink = suspension.x - suspension.y * v.z + suspension.z * v.x;   // the front of the car is at -z, its right side at +x
	v.y -= sink * (1.0 - pivot.w) * springs_shown(drive_mode);
}

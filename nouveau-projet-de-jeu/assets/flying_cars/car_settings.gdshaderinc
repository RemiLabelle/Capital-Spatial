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
/** 1 = flying, 0 = parked: no jets, the rotors stand still. */
instance uniform float engine_power : hint_range(0.0, 1.0), instance_index(5) = 1.0;

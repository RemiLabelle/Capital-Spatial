shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Soft light in the dirty air: halo around a lamp, pool of light on the ground, beam of a searchlight. Goes on a flat quad.

const int HALO = 0;
const int BEAM = 1;
const int BAR = 2;

const int FIXED = 0;
const int UPRIGHT = 1;
const int FULL = 2;

uniform int shape : hint_enum("Halo", "Beam", "Bar") = 0; // beam: starts at the top of the quad and fades towards the bottom. Bar: soft left and right
uniform int turn : hint_enum("Fixed", "Upright", "Full") = 0; // how the quad turns to the viewer: not at all, around its upright axis, completely
uniform vec3 color : source_color = vec3(1.0); // times the colour painted in Blender
uniform float power : hint_range(0.0, 4.0) = 0.5;
uniform float softness : hint_range(0.5, 6.0) = 2.0;

varying float near;

void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	if (turn != FIXED) {
		vec3 to_viewer = normalize(CAMERA_POSITION_WORLD - centre);
		vec3 up = turn == FULL ? INV_VIEW_MATRIX[1].xyz : normalize(MODEL_MATRIX[1].xyz);
		vec3 right = normalize(cross(up, to_viewer));
		up = turn == FULL ? cross(to_viewer, right) : up;
		mat4 turned = mat4(vec4(right * length(MODEL_MATRIX[0].xyz), 0.0), vec4(up * length(MODEL_MATRIX[1].xyz), 0.0), vec4(cross(right, up), 0.0), MODEL_MATRIX[3]);
		MODELVIEW_MATRIX = VIEW_MATRIX * turned;
	}
	near = smoothstep(0.5, 4.0, distance(CAMERA_POSITION_WORLD, (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz)); // no white flash when the viewer walks through it
}

void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	float light;
	if (shape == HALO) {
		light = pow(max(1.0 - length(p), 0.0), softness);
	} else if (shape == BEAM) {
		float half_width = mix(0.12, 1.0, UV.y); // a cone
		light = pow(max(1.0 - p.x / half_width, 0.0), softness) * pow(1.0 - UV.y, 1.5) * smoothstep(0.0, 0.01, UV.y);
	} else {
		light = pow(max(1.0 - p.x, 0.0), softness) * pow(max(1.0 - p.y, 0.0), 0.6);
	}
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * color * light * power * near;
}

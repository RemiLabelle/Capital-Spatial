shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
// The embers streaming back from the bow shock, with no simulation: a MultiMesh of 1 m quads, all at the sparks' node,
// and spark INSTANCE_ID placed from its number and the timeline's real seconds (fx_seconds) alone, so a seek lands on
// the same sparks and every frame rate draws the same flight. Each starts on the bow shock's outer shell, a little way
// back from its tip, flies back along +Z at its own speed, leaning up to `spread` off it, and starts again every
// `lifetime` seconds at its own phase. Each is a thin streak along its flight, turned to face the camera, its head the
// brighter; `amount` shows that share of the sparks, picked by number, so it can be keyed.
#include "res://assets/cutscenes/eve_entry/plasma/plasma.gdshaderinc"

uniform float amount : hint_range(0.0, 1.0) = 0.0; // the share of the sparks shown
uniform float lifetime = 1.2; // s: a spark's flight, from the bow shock back
uniform float speed_min = 30.0; // m/s
uniform float speed_max = 80.0; // m/s
uniform float spread = 3.0; // degrees: the most a spark's flight leans off +Z
uniform int seed = 99; // picks each spark's start, flight and phase
uniform vec3 spark_color : source_color = vec3(1.0, 0.55, 0.16); // PlasmaLook.SparkColor; the hottest turn core_color
uniform float streak_length = 2.2; // m: the shortest streak; a fast one is a 60 fps frame's flight, speed / 60
uniform float streak_width = 0.05; // m
// The bow shock's outer shell, from PlasmaSparks (a PlasmaTubeMesh's defaults), in metres: its tip and open end on the
// Z axis, then its half-width, its height over its width and its middle's height, each at its tip (x) and open end (y).
uniform float shock_tip_z = -5.95;
uniform float shock_end_z = 2.65;
uniform vec2 shock_width = vec2(0.05, 7.2348);
uniform vec2 shock_height_ratio = vec2(0.62, 0.62);
uniform vec2 shock_axis_y = vec2(1.5, 2.6);

// Where on the bow shock's length the sparks start, from its tip (0) to its open end (1): the preview's.
const float START_FROM = 0.12;
const float START_TO = 0.42;

varying float life; // how bright the spark is for its age: 0 at its start, 1 soon after, fading to 0 at its end
varying float hotness; // 0 to 1: how hot this spark burns

// A direction of length 1; a zero vector gives zero, not a division by zero.
vec3 direction(vec3 v) {
	return v / max(length(v), 1e-4);
}

// Spark `spark`'s number k (0 to 7), from 0 to 1: a hash of (8 × spark + k, seed), eight numbers of its own.
float spark_number(int spark, int k) {
	return plasma_hash(ivec2(spark * 8 + k, seed));
}

// A point of the bow shock's shell: u of the way from its tip to its open end, turn of the way around it (0 to 1).
// The ring PlasmaTubeMesh draws at u.
vec3 shock_point(float u, float turn) {
	float half_width = mix(shock_width.x, shock_width.y, sqrt(max(u, 0.0)));
	float half_height = half_width * mix(shock_height_ratio.x, shock_height_ratio.y, u);
	float middle_y = mix(shock_axis_y.x, shock_axis_y.y, smoothstep(0.0, 0.5, u));
	float angle = turn * TAU;
	return vec3(cos(angle) * half_width, middle_y + sin(angle) * half_height, mix(shock_tip_z, shock_end_z, u));
}

void vertex() {
	int spark = INSTANCE_ID;
	float shown = spark_number(spark, 0) < amount ? 1.0 : 0.0;
	vec3 start = shock_point(mix(START_FROM, START_TO, spark_number(spark, 1)), spark_number(spark, 2));
	// Its flight: leaning off +Z by up to spread, evenly over the cone, at its own speed.
	float lean = radians(spread) * sqrt(spark_number(spark, 3));
	float around = TAU * spark_number(spark, 4);
	vec3 flight = vec3(sin(lean) * cos(around), sin(lean) * sin(around), cos(lean));
	float speed = mix(speed_min, speed_max, spark_number(spark, 5));
	float span = max(lifetime, 1e-4);
	float age = mod(fx_seconds + spark_number(spark, 6) * span, span);
	vec3 centre = (MODEL_MATRIX * vec4(start + flight * speed * age, 1.0)).xyz;
	vec3 along = direction((MODEL_MATRIX * vec4(flight, 0.0)).xyz);
	vec3 side = direction(cross(along, CAMERA_POSITION_WORLD - centre));
	// A hidden spark's quad is a point: nothing to draw.
	float streak = max(streak_length, speed / 60.0) * shown;
	vec3 world = centre + along * VERTEX.y * streak + side * VERTEX.x * streak_width * shown;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	float t = age / span;
	// A spark that starts again fades in over the first 5% of its life, so it does not pop in.
	life = smoothstep(0.0, 0.05, t) * mix(0.6, 1.0, clamp(t / 0.15, 0.0, 1.0)) * clamp((1.0 - t) / 0.85, 0.0, 1.0);
	hotness = spark_number(spark, 7);
}

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	// UV.y is 0 at the streak's head, ahead along its flight.
	float strength = across * across * (0.3 + 0.7 * (1.0 - UV.y)) * life;
	float spark_heat = 0.2 + 0.55 * life * hotness;
	vec3 colour = mix(spark_color * mix(0.55, 1.0, smoothstep(0.2, 0.5, spark_heat)), core_color,
		smoothstep(0.45, 0.8, spark_heat));
	ALBEDO = colour * strength * 2.2 * brightness;
}

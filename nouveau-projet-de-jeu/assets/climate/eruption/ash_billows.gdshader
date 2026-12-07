shader_type spatial;
render_mode unshaded;
// The eruption's ash, as the preview draws it (ERUPT[1], its lines 462-470): the instances of one BillowField, either
// the column that climbs out of the crater (kind 0, 26 billows) or the flat cloud it spreads into over the zone (kind 1,
// 34 billows, cloud_a = (turn, share of the radius, height, size) and cloud_b.x = shade a billow). Each billow of the
// column rises continuously, its u = fract(i/26 + t * 0.06) the share of its 16.7 s climb, swirls outward and bends
// toward the zone (bend, m); the column reaches full height from t = W - 1 to W + 3 and keeps rising in the dissipation.
// The cloud spreads over t = W - 3 to W + 5 on a Vogel disc of 24 m, 30 m up, and shrinks toward half size with Clearing.
// Fixes to the preview: both are also times Presence (nothing at Gone) and, as the sand wall's billows, times
// smoothstep(0, 1, t), so that nothing shows at Play() or with the zeros the editor sends.

#include "res://assets/climate/common/climate_place.gdshaderinc"
#include "res://assets/climate/common/billow.gdshaderinc"

const int CLEARING = 2; // Clearing's channel in the curve table's row 0
const int PRESENCE = 3; // Presence's
const vec3 ASH_DARK = vec3(0.317647, 0.290196, 0.270588); // #514a45
const vec3 ASH_LIGHT = vec3(0.431373, 0.396078, 0.372549); // #6e655f
const vec3 CLOUD_DARK = vec3(0.450980, 0.415686, 0.388235); // #736a63
const float COLUMN_RATE = 0.06; // 1 / 16.7 s
const float COLUMN_HEIGHT = 30.0; // m
const float CLOUD_HEIGHT = 30.0; // m above the root
const float CLOUD_RADIUS = 24.0; // m
const float SHOWN = 0.02; // m: a billow this small is not drawn

uniform int kind; // 0 the column, 1 the cloud
uniform vec3 crater; // the crater's lava lake, in the root's frame
uniform vec2 bend; // m the column leans toward the zone at its top
uniform vec2 cloud_centre; // m: where the cloud's disc is centred (x, z)
uniform vec4 cloud_a[34];
uniform vec4 cloud_b[34];

varying flat vec3 ash;
varying flat float emissive;

float eased(float from, float to, float x) {
	float span = to - from;
	float share = clamp((x - from) / (abs(span) < 1e-4 ? 1e-4 : span), 0.0, 1.0);
	return share * share * (3.0 - 2.0 * share);
}

void vertex() {
	uint id = uint(INSTANCE_ID);
	float t = run_time;
	float w = phase_times.x;
	float clearing = curve(0, CLEARING, t);
	float presence = curve(0, PRESENCE, t);
	vec3 centre;
	float size;
	float flatten = 1.0;
	float yaw;
	if (kind == 0) {
		float i = float(min(id, 25u));
		float g = mix(0.55 * eased(0.0, w, t), 1.0, eased(w - 1.0, w + 3.0, t));
		float u = fract(i / 26.0 + t * COLUMN_RATE);
		float swirl = 1.0 + u * 5.0;
		float turn = i * 2.1 + t * 0.4;
		centre = crater + vec3(sin(turn) * swirl + u * u * bend.x, u * COLUMN_HEIGHT * g, cos(turn) * swirl);
		centre.z += u * u * bend.y * g;
		size = (2.4 + u * 5.0) * g * min(1.0, u * 8.0) * min(1.0, (1.0 - u) * 5.0) * presence;
		ash = mix(ASH_DARK, ASH_LIGHT, u);
		emissive = 0.38;
		yaw = i + t * 0.2;
		if (id >= 26u) {
			size = 0.0;
		}
	} else {
		uint at = min(id, 33u);
		vec4 a = cloud_a[at];
		float spread = eased(w - 3.0, w + 5.0, t);
		float angle = a.x + t * 0.05;
		float radius = a.y * CLOUD_RADIUS * spread;
		centre = vec3(cloud_centre.x + cos(angle) * radius, CLOUD_HEIGHT + a.z, cloud_centre.y + sin(angle) * radius);
		size = a.w * spread * (1.0 - clearing * 0.5) * presence;
		ash = mix(CLOUD_DARK, ASH_DARK, cloud_b[at].x);
		emissive = 0.3;
		flatten = 0.55;
		yaw = float(at);
		if (id >= 34u) {
			size = 0.0;
		}
	}
	size *= smoothstep(0.0, 1.0, t);
	if (size <= SHOWN) {
		size = 0.0; // every corner on the centre: nothing to draw
	}
	VERTEX = billow_vertex(VERTEX, centre, size, flatten, yaw);
	billow_normal = billow_normal_of(NORMAL, flatten, yaw);
}

void fragment() {
	ALBEDO = billow_colour(ash, COLOR.rgb, billow_normal, emissive);
}

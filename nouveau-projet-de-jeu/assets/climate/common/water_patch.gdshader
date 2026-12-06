shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled;
// The tidal wave's water (WaterPatch): a grid in the shore frame over the patch of shore its effect read, where the sea
// is cut away (SeaCut). Its vertices stand water.gdshaderinc's height above the sea's level. At rest it is Ève's sea:
// it is lit by the scene and drawn through sea_look.gdshaderinc, the sea's own look and waves, the waves taken in the
// world as the sea takes them, and WaterPatch gives it the values the Sea's material holds. The one difference: the
// water the eye looks through is not read from the depth of what is drawn behind it but marched along the view ray
// through the ground's height map, down to the ground or into the bottomless deep. As the water rises above the sea
// its colour lifts toward the preview's turquoise, and its foam is white. From below, its underside is the sea's deep
// colour. It writes its depth, so that the sprites drawn after it are hidden behind the wave's face; WaterPatch draws
// it at priority 3, after the warning disc, which shows faintly through it. With the editor's zeros (total 0) its
// vertices collapse and it draws nothing.
// Its grid reaches past the patch's box, where it draws nothing: each pixel outside the box is discarded, the exact
// complement of the sea's cut, which is decided once a pixel too. So on every pixel of the cut's edge one of the two
// draws all the samples, and no background shows through between them.

#include "res://assets/surface/sea/sea_look.gdshaderinc"
#include "res://assets/climate/common/water.gdshaderinc"

uniform vec3 face_color : source_color = vec3(0.388235, 0.862745, 0.796078); // #63dccb: thin water on the wave
uniform vec3 body_color : source_color = vec3(0.105882, 0.498039, 0.709804); // #1b7fb5: the wave's body
uniform vec3 foam_color : source_color = vec3(0.96, 0.99, 0.99);

const float SLOPE_STEP = 0.25; // m between the heights whose difference is the water's slope
const float LIFT_FROM = 0.2; // m above the sea where the lift starts: the ripples reach 0.16 m, and are still the sea
const float LIFT_RISE = 1.0; // m more, above which the water has its whole turquoise lift
const float FACE_ALPHA = 0.8; // the preview's water's alpha: the least a lifted face shows
const float BOTTOMLESS_THROUGH = 1000.0; // m of water looked through where the map has no ground
// The march along the view ray, at most MARCH_STEPS steps and MARCH_REACH m: through that much water the sea is
// already 98 % its deep colour, and a ray that goes on that far is taken for the bottomless deep. A step is
// MARCH_SHARE of the ray's height over the ground, at least MARCH_STEP m and at most MARCH_LONGEST m: fine where the
// ground is near, which is where its depth shows, coarse over deep water. (Stopping where the ray leaves the map's
// box breaks the sea's seam with the patch, and skipping the march over deep water gained nothing: climate_sea_test.)
const float MARCH_STEP = 0.25; // m
const float MARCH_SHARE = 0.5;
const float MARCH_LONGEST = 6.0; // m
const float MARCH_REACH = 24.0; // m
const int MARCH_STEPS = 64;

varying vec2 place; // the world's x, z, as in sea.gdshader: the sea's waves lie in the world
varying vec2 shore; // the shore frame's x, z: the grid's own
varying vec2 slope; // the water's rise per metre along the shore frame's x and z
varying float water; // the water's height above the root, in metres
varying float rise; // how far the water stands above the sea, in metres; 0 below it
varying float foam_share;

// How many metres of water the eye looks through from `from` (in the shore frame, its height above the root) along
// the unit `way` away from the eye: the ray's length down to the ground, found between two steps, or
// BOTTOMLESS_THROUGH where it reaches the bottomless deep or goes on past the march. The ground is the height map's,
// held at the patch's edges; 0 where `from` lies under it.
float water_through_along(vec3 from, vec3 way) {
	float travelled = 0.0;
	float above = from.y - grid_height(patch_heights, patch_box, patch_rows, from.xz);
	if (above <= 0.0) {
		return 0.0;
	}
	for (int i = 0; i < MARCH_STEPS; i++) {
		float stride = clamp(above * MARCH_SHARE, MARCH_STEP, MARCH_LONGEST);
		float next = travelled + stride;
		if (next > MARCH_REACH) {
			return BOTTOMLESS_THROUGH;
		}
		vec3 at = from + way * next;
		float ground = grid_height(patch_heights, patch_box, patch_rows, at.xz);
		if (ground <= CLIMATE_BOTTOMLESS) {
			return BOTTOMLESS_THROUGH;
		}
		float now = at.y - ground;
		if (now <= 0.0) {
			return travelled + stride * above / max(above - now, 1e-4);
		}
		above = now;
		travelled = next;
	}
	return BOTTOMLESS_THROUGH;
}

void vertex() {
	shore = VERTEX.xz;
	float foam;
	float unused;
	float height = water_height(shore, foam);
	slope = vec2(water_height(shore + vec2(SLOPE_STEP, 0.0), unused) - height,
		water_height(shore + vec2(0.0, SLOPE_STEP), unused) - height) / SLOPE_STEP;
	foam_share = foam;
	rise = max(height, 0.0);
	water = sea_level + height;
	VERTEX.y = water;
	NORMAL = normalize(vec3(-slope.x, 1.0, -slope.y));
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	if (total <= 0.0) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	float pixel = length(fwidth(place)); // metres of sea one pixel spans here, taken before any branch
	if (FRONT_FACING) {
		// The sea's waves tilt a level surface; here they tilt the water's own, their slopes added in the world.
		vec3 level = (INV_VIEW_MATRIX * vec4(sea_normal(place, pixel, VIEW_MATRIX), 0.0)).xyz;
		vec2 tilt = (MODEL_MATRIX * vec4(slope.x, 0.0, slope.y, 0.0)).xz;
		vec2 slopes = level.xz / max(level.y, 1e-3) - tilt;
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(slopes.x, 1.0, slopes.y)), 0.0)).xyz);
		float ground = patch_ground_at(shore);
		// The way away from the eye, turned from the world into the shore frame: the grid's frame only turns.
		vec3 away = transpose(mat3(MODEL_MATRIX)) * -(INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
		float through = ground <= CLIMATE_BOTTOMLESS ? BOTTOMLESS_THROUGH
			: water_through_along(vec3(shore.x, water, shore.y), normalize(away));
		vec4 sea = sea_colour(NORMAL, VIEW, through);
		float lift = smoothstep(LIFT_FROM, LIFT_FROM + LIFT_RISE, rise);
		vec3 face = mix(face_color, body_color, smoothstep(0.3, 6.0, water - ground));
		ALBEDO = mix(mix(sea.rgb, face, lift), foam_color, foam_share);
		ALPHA = mix(mix(sea.a, max(sea.a, FACE_ALPHA), lift), 1.0, foam_share);
		ROUGHNESS = 0.12; // the sun glints on it, as on the sea
	} else {
		ALBEDO = vec3(0.0);
		EMISSION = deep_color;
		ALPHA = 1.0;
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
	}
	// Last, so that the derivatives above see every pixel of the quad: outside the patch's box the sea draws.
	vec2 far_corner = patch_box.xy + vec2(patch_box.w, patch_rows) * patch_box.z;
	if (any(lessThan(shore, patch_box.xy)) || any(greaterThan(shore, far_corner))) {
		discard;
	}
}

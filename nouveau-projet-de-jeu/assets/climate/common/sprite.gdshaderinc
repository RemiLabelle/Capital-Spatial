// A sprite field (SpriteField): one slot an instance, each drawn as a quad whose corners stand at ±1, as one of its
// emitter's particles when its slot is alive (climate_slots.gdshaderinc). A particle is born at a random point of its
// spawn, flies p₀ + v₀·a + ½·g·a² for its age a, grows from size0 to size1, fades in and out over its life, and faces
// the camera, lies flat or streaks along its flight. Its alpha and size are also times the run's Presence, so nothing
// is left in the air at Gone. sprite_mix.gdshader and sprite_add.gdshader are this, blended two ways.
// Every random value of one life is climate_random(slot, cycle, salt): salt 1 is the slots' own.
#ifndef CLIMATE_SPRITE
#define CLIMATE_SPRITE

#include "res://assets/climate/common/climate_slots.gdshaderinc"

// The emitter (Emitter), each value as SpriteField.Configure sends it. Its peak rate is accept_scale × slots / life.
uniform float life; // s a particle lives
uniform float slots; // the field's instances
uniform float accept_scale; // a cycle lives when its hash is below the rate curve times this
uniform int rate_curve; // the curve that scales the rate: row × 4 + channel of the curve table (Emitter.Rate)
uniform int spawn; // where particles are born: 0 in a disc round the root; 1 on the crest, in the shore frame
uniform float reach; // m: the disc's radius, or how far either side of the crest's middle the crest's particles spread
uniform float along; // m: how far, either way, the crest's particles spread along the shore frame's x from the crash
uniform vec2 height; // m above the ground or the sea at birth: from, to
uniform vec2 velocity_x; // m/s along the event frame's x at birth: from, to
uniform vec2 velocity_y;
uniform vec2 velocity_z;
uniform float gravity; // m/s² along y
uniform float size0; // m: half the quad's width at birth
uniform float size1; // m: and at death
uniform vec3 colour0; // a particle takes a colour between these two
uniform vec3 colour1;
uniform float alpha;
uniform int shape; // 0 a hard square, 1 a soft disc, 2 a hexagon, 3 a soft square (Emitter.Shape)
uniform int facing; // 0 toward the camera, 1 flat on the ground's plane, 2 a streak along its flight (Emitter.Facing)
uniform float streak_scale; // s: a streak reaches its velocity times this before and behind it
uniform float width; // m: half a streak's width
uniform float fade_in; // a particle fades in over the first 1 / fade_in of its life
uniform float fade_out; // and out over its last 1 / fade_out
uniform float spin; // rad/s
// Above 0, a sprite fades out as the camera comes near it: from 3 × near_fade × its size away to near_fade × its size.
uniform float near_fade;

// Spawn 2: at one of the field's spots (a crater, a fissure's spurt), in the event frame, a particle's own pick of
// spot_count; `reach` spreads it in a disc round the spot and `height` is above the spot.
uniform vec3 spot_at[16];
uniform int spot_count;

const int SPOTS = 2; // spawn: at the spots
const int CREST = 1; // spawn: on the crest
const float CREST_FALL = 3.4; // s the crest takes to fall (TidalWaveLook.CrestHeight): the spray's height shrinks over it
const int SOFT = 1;
const int HEX = 2;
const int SOFT_SQUARE = 3;
const int FLAT = 1;
const int STREAK = 2;
const vec3 HIDDEN = vec3(0.0, 0.0, 1.0); // behind the camera, in view space: clipped away

varying vec2 corner; // where in the quad: ±1 at its corners
varying flat vec3 sprite_colour;
varying flat float sprite_alpha;

// A random value of one life between `range`'s two ends.
float spread(vec2 range, uint id, uint cycle, uint salt) {
	return mix(range.x, range.y, climate_random(id, cycle, salt));
}

void vertex() {
	uint id = uint(INSTANCE_ID);
	uint cycle;
	float age;
	float birth;
	int rate_row = rate_curve / 4;
	bool alive = slot_alive(id, life, slots, accept_scale, rate_row, rate_curve - rate_row * 4, cycle, age, birth);
	float lived = clamp(age / max(life, 1e-3), 0.0, 1.0); // the share of its life gone
	float presence = curve(0, 3, run_time);
	float size = mix(size0, size1, lived) * presence;
	sprite_alpha = alpha * min(1.0, lived * fade_in) * min(1.0, (1.0 - lived) * fade_out) * presence;
	sprite_colour = mix(colour0, colour1, climate_random(id, cycle, 8u));

	vec3 velocity = vec3(spread(velocity_x, id, cycle, 5u), spread(velocity_y, id, cycle, 6u),
		spread(velocity_z, id, cycle, 7u));
	vec3 at;
	if (spawn == CREST) {
		// Born on the crest, in the shore frame: along the shore frame's x within `along` of where the crash is at its
		// birth, across it within `reach` either side, `height` above the ground or the sea, the height spread shrinking as
		// the crest falls. Its velocity is the shore frame's too: both are turned into the event frame.
		float cos_turn = cos(shore_angle);
		float sin_turn = sin(shore_angle);
		vec2 crest = vec2(curve(1, 1, birth) + spread(vec2(-along, along), id, cycle, 2u),
			spread(vec2(-reach, reach), id, cycle, 3u));
		float shrink = max(1.0 - (birth - phase_times.x) / CREST_FALL, 0.0);
		float lift = height.x + (height.y - height.x) * climate_random(id, cycle, 4u) * shrink;
		float base = max(patch_ground_at(crest), sea_level);
		velocity.xz = vec2(cos_turn * velocity.x + sin_turn * velocity.z, -sin_turn * velocity.x + cos_turn * velocity.z);
		at = vec3(cos_turn * crest.x + sin_turn * crest.y, base + lift, -sin_turn * crest.x + cos_turn * crest.y);
	} else if (spawn == SPOTS) {
		int pick = clamp(int(climate_random(id, cycle, 9u) * float(max(spot_count, 1))), 0, 15);
		float turn = climate_random(id, cycle, 2u) * TAU;
		vec2 born = vec2(cos(turn), sin(turn)) * sqrt(climate_random(id, cycle, 3u)) * reach;
		vec3 spot = spot_at[pick];
		at = vec3(spot.x + born.x, spot.y + spread(height, id, cycle, 4u), spot.z + born.y);
		alive = alive && spot_count > 0;
	} else {
		// Born in the disc round the root, `height` above the ground or the sea under its birthplace.
		float turn = climate_random(id, cycle, 2u) * TAU;
		vec2 born = vec2(cos(turn), sin(turn)) * sqrt(climate_random(id, cycle, 3u)) * reach;
		at = vec3(born.x, max(ground_at(born), sea_level) + spread(height, id, cycle, 4u), born.y);
	}
	at += velocity * age;
	at.y += 0.5 * gravity * age * age;
	vec3 centre = (MODELVIEW_MATRIX * vec4(at, 1.0)).xyz;
	float near_edge = near_fade * size;
	if (near_edge > 0.0) {
		sprite_alpha *= smoothstep(near_edge, 3.0 * near_edge, length(centre));
	}

	corner = VERTEX.xy;
	float angle = spin * age;
	vec2 turned = vec2(cos(angle) * corner.x - sin(angle) * corner.y, sin(angle) * corner.x + cos(angle) * corner.y)
		* size;
	vec3 offset = vec3(turned, 0.0); // in view space: toward the camera
	if (facing == FLAT) {
		offset = mat3(MODELVIEW_MATRIX) * vec3(turned.x, 0.0, turned.y);
	} else if (facing == STREAK) {
		vec3 axis = mat3(MODELVIEW_MATRIX) * (velocity + vec3(0.0, gravity * age, 0.0)) * streak_scale * presence;
		vec3 side = cross(axis, centre); // across the streak as the camera sees it
		offset = side * (width * presence / max(length(side), 1e-6)) * corner.x + axis * corner.y;
	}
	VERTEX = alive && sprite_alpha > 0.0 ? centre + offset : HIDDEN;
}

void fragment() {
	float shown = sprite_alpha;
	vec2 from_centre = abs(corner);
	if (shape == SOFT) {
		shown *= 1.0 - smoothstep(0.1, 1.0, length(corner));
	} else if (shape == HEX) {
		if (max(from_centre.x * 0.866 + from_centre.y * 0.5, from_centre.y) > 0.95) {
			discard;
		}
	} else if (shape == SOFT_SQUARE) {
		shown *= (1.0 - smoothstep(0.25, 1.0, from_centre.x)) * (1.0 - smoothstep(0.25, 1.0, from_centre.y));
	}
	ALBEDO = sprite_colour;
	ALPHA = shown;
}

#endif

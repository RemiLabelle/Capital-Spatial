shader_type spatial;
render_mode blend_premul_alpha, unshaded, cull_disabled, depth_draw_never, fog_disabled;
// The bow shock: a glowing shell around the nose and the front of the ship, seen from outside. Its mesh, a
// PlasmaTubeMesh, has UV.x = turns around the ship and UV.y = 0 at its tip, in front of the nose, to 1 at its open
// end; BowShock gives the mesh's tip_z and end_z. White-hot at the tip, the ramp's colours along the edges, streaks
// flowing back. The outline is soft and ragged (no clean ellipse), and from behind, looking into its open end, the
// inner wall shows as a hot corona around the ship's outline instead of a swirl of flame tongues.
// The fire is light, ALBEDO, laid over what is behind it as far as it covers it, ALPHA = cover * coverage: blended
// premultiplied, the pixel is light + (1 - cover * coverage) * behind. Its coverage is its glow times cover_gain, up to 1 (the light is
// the ramp's colour times the glow), so at cover 0 it only adds light, the preview's look.
#include "res://assets/cutscenes/eve_entry/plasma/plasma.gdshaderinc"

uniform float fresnel_power = 2.2; // more = a thinner, sharper rim
uniform float rim : hint_range(0.0, 1.0) = 0.0; // widens the rim, fresnel_power kept: 0 = the preview's rim
uniform float face_glow = 0.22; // glow where the shell is seen face-on (the rim is always bright)
uniform float tip_glow = 2.4; // the white-hot spot in front of the nose
uniform float streak_contrast = 1.0; // more = sharper flame tongues
uniform float silhouette_soft = 0.3; // the glow fades out over this much facing at the shell's outline
uniform float tip_z = -5.95; // m, in the shell's space (the ship's): where its tip is
uniform float end_z = 2.65; // m: where its open end is; a camera behind it looks into the shell
uniform float centre_y = 2.3; // m: the height of the shell's middle (halfway from tip_z to end_z), for "camera ahead?"
uniform vec3 face_point = vec3(-0.62, 2.38, -1.95); // m, in the shell's space (the ship's): his face
uniform float face_clear : hint_range(0.0, 1.0) = 0.0; // how much fire the cone from the camera to his face clears
// The cone's half-angle in degrees, its edge ragged by the flames (0.6 to 1.4 times it), then how many more degrees
// the clearing fades out over. The preview kept the middle of the picture clear at its opening's 16° field of view,
// up to 0.55 picture heights either side, faded out by 0.95: about 9° and 15° from the line of sight.
uniform float face_cone = 9.0;
uniform float face_cone_soft = 6.0;
uniform float cover : hint_range(0.0, 1.0) = 0.0; // 0 = the fire adds light only; 1 = it covers what is behind it
uniform float cover_gain = 2.0; // how fast the covering grows with the glow: more = the fire covers what is behind it sooner

varying vec3 local_camera;
varying vec3 local_vertex;
varying float outer_side; // > 0 where the camera sees the outside of the shell, < 0 where it sees the inner wall

// A direction of length 1; a zero vector (the camera on the point) gives zero, not a division by zero.
vec3 direction(vec3 v) {
	return v / max(length(v), 1e-4);
}

void vertex() {
	local_camera = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	local_vertex = VERTEX;
	outer_side = dot(-NORMAL, direction(local_camera - VERTEX)); // the mesh's normals point into the shell
}

void fragment() {
	float u = UV.y;
	float facing = abs(dot(direction(NORMAL), VIEW));
	float fresnel = pow(max(1.0 - facing, 0.0), fresnel_power);
	fresnel = mix(fresnel, sqrt(fresnel), rim);
	float flow = fx_time * 2.6;
	// Flames: streaks stretched along the flow, sliding back; finer threads on top.
	float tongues = plasma_fbm_wrapped(vec2(UV.x, u * 2.6 * noise_scale - flow), int(round(18.0 * noise_scale)));
	float threads = plasma_fbm_wrapped(vec2(UV.x, u * 1.1 - flow * 1.3), int(round(56.0 * noise_scale)));
	float contrast = max(streak_contrast, 1e-4);
	float sharp = 0.3 * contrast;
	tongues = smoothstep(0.55 - sharp, 0.55 + 0.3 / contrast, tongues);
	threads = smoothstep(0.6 - sharp, 0.6 + 0.35 / contrast, threads);
	float flicker = 0.85 + 0.3 * plasma_noise(vec2(fx_time * 7.0, 3.1));
	float along = 1.0 - smoothstep(0.18, 0.92, u); // gone before the open end, so it never shows as a ring
	float tip = exp(-u * 10.0) * tip_glow;
	float edge = fresnel * (1.0 - 0.7 * u);
	float body = (0.18 + 1.5 * tongues + 0.7 * threads) * along;
	float glow = heat * (tip + edge * body * 1.5 + body * face_glow) * flicker;
	float hot = clamp(heat * (tip * 0.6 + 0.45 * edge + 0.35 * tongues * (1.0 - u)) * (0.35 + 0.65 * heat), 0.0, 1.0);
	// A soft, ragged outline: the glow fades before the shell's edge, by a noisy amount, so the front flares out.
	float ragged = plasma_fbm_wrapped(vec2(UV.x, u * 1.5 - flow * 0.7), int(round(9.0 * noise_scale)));
	glow *= smoothstep(0.0, max(silhouette_soft * (0.3 + 1.4 * ragged), 1e-4), facing);
	// Seen from ahead, the shell's outline is its open end (not a fold), so the glow must stop well before it, at a
	// ragged distance: flames licking back around the front instead of a clean ellipse.
	vec3 shell_centre = vec3(0.0, centre_y, 0.5 * (tip_z + end_z));
	float ahead = smoothstep(0.35, 0.9, -direction(local_camera - shell_centre).z);
	float reach = mix(1.0, 0.3 + 0.45 * ragged, ahead);
	glow *= 1.0 - smoothstep(reach - 0.2, reach + 0.05, u);
	// From behind, the inner wall is seen through the open end: a corona hugging the ship's outline (hot close to the
	// nose, which is close to the hull's outline on screen), slow rays rather than flame tongues.
	float behind = smoothstep(end_z - 1.0, end_z + 6.0, local_camera.z);
	if (outer_side < 0.0 && behind > 0.0) {
		float rays = plasma_fbm_wrapped(vec2(UV.x, u * 0.8 - flow * 0.5), int(round(7.0 * noise_scale)));
		float corona = heat * exp(-u * 3.2) * (0.3 + 1.0 * rays) * 1.3 * flicker;
		float corona_hot = clamp(heat * (0.5 + 0.45 * exp(-u * 4.0)) * (0.4 + 0.6 * heat), 0.0, 1.0);
		glow = mix(glow, corona, behind);
		hot = mix(hot, corona_hot, behind);
	}
	// His face: the fire along view rays near the line from the camera to face_point goes, as much as face_clear asks,
	// so his face shows clear through the shell. The cone's edge follows the flames, so they lick at it.
	float off_face = acos(clamp(dot(direction(local_vertex - local_camera), direction(face_point - local_camera)),
		-1.0, 1.0));
	float cone_edge = radians(face_cone) * (0.6 + 0.8 * ragged);
	float in_cone = 1.0 - smoothstep(cone_edge, cone_edge + max(radians(face_cone_soft), 1e-4), off_face);
	glow *= 1.0 - face_clear * in_cone;
	ALBEDO = plasma_ramp(hot) * glow * brightness;
	ALPHA = cover * clamp(glow * cover_gain, 0.0, 1.0);
}

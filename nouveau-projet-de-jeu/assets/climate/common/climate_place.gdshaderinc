// What every climate shader knows of its run and its place, as the effect sends it (ClimateEffect): the clock, the
// run's curves, the ground's heights round the zone and, for the wave, along the shore, the shore's turn and the sea's
// level. Positions are in the event frame, the effect root's, in metres. The shore frame is the event frame turned by
// shore_angle about +Y, as Godot turns a node, so that its +X points out to sea.
// The editor sends zeros: every divisor here has a floor, so that a scene opened there draws nothing rather than NaN.
#ifndef CLIMATE_PLACE
#define CLIMATE_PLACE

uniform float run_time; // s since Play()
uniform float total; // s: warning, active and dissipation together
uniform vec3 phase_times; // s: the warning's, the active phase's and the dissipation's lengths
// The run's curves (CurveTable): two rows of 256 samples spread over the run. Row 0 holds Build, Strength, Clearing
// and Presence; row 1 the event's own.
uniform sampler2D curves : filter_linear, repeat_disable;
// The ground round the zone, in metres above the root, a texel a cell: column = x, row = z of the event frame.
uniform sampler2D zone_heights : filter_nearest;
uniform vec4 zone_box; // the zone's grid: its min x and min z, its step (m) and its columns
uniform float zone_rows;
// The ground along the shore, for the wave: the same in the shore frame, bottomless (-1000) where no ground is.
uniform sampler2D patch_heights : filter_nearest;
uniform vec4 patch_box;
uniform float patch_rows;
uniform float shore_angle; // rad: the shore frame's turn
uniform float sea_level; // m above the root; -1000 with no sea

const float CLIMATE_BOTTOMLESS = -1000.0; // m: under every sea

// The curve in `channel` of `row` at t seconds into the run: linear between the samples' centres, held at the ends.
float curve(int row, int channel, float t) {
	vec4 samples = texture(curves, vec2(t / max(total, 1e-3), (float(row) + 0.5) / 2.0));
	return samples[channel];
}

// The height at p of a grid of `box` (min x, min z, step, columns) and `rows`: bilinear between the cells' centres and
// clamped at the edges, as HeightGrid.Sample does. It is done by hand with texelFetch, so that every driver gives the
// same height.
float grid_height(sampler2D heights, vec4 box, float rows, vec2 p) {
	vec2 cells = max(vec2(box.w, rows), vec2(1.0));
	vec2 at = clamp((p - box.xy) / max(box.z, 1e-3) - 0.5, vec2(0.0), cells - 1.0);
	ivec2 low = ivec2(floor(at));
	ivec2 high = min(low + 1, ivec2(cells) - 1);
	vec2 share = at - vec2(low);
	float near = mix(texelFetch(heights, low, 0).r, texelFetch(heights, ivec2(high.x, low.y), 0).r, share.x);
	float far = mix(texelFetch(heights, ivec2(low.x, high.y), 0).r, texelFetch(heights, high, 0).r, share.x);
	return mix(near, far, share.y);
}

// The ground's height under a point of the event frame's x/z plane, in metres above the root.
float ground_at(vec2 event_xz) {
	return grid_height(zone_heights, zone_box, zone_rows, event_xz);
}

// The ground's height under a point of the shore frame's x/z plane, in metres above the root; bottomless outside the
// patch's box.
float patch_ground_at(vec2 shore_xz) {
	vec2 far_corner = patch_box.xy + vec2(patch_box.w, patch_rows) * patch_box.z;
	if (any(lessThan(shore_xz, patch_box.xy)) || any(greaterThan(shore_xz, far_corner))) {
		return CLIMATE_BOTTOMLESS;
	}
	return grid_height(patch_heights, patch_box, patch_rows, shore_xz);
}

#endif

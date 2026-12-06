// The space of the time warp, shared by its backdrop and its stars. On screen, lengths are in view
// heights (H) from the view's centre, y pointing down; in depth, z runs from the eye (NEAR) to the
// far end of the tube (FAR). WarpTunnel sends the uniforms; the look of the space lives here.

const float NEAR = 0.08;
const float FAR = 5.0;
const float WALL = 0.42; // the radius of the tube
const float FOCAL = 0.5; // a point at depth z and distance d from the axis shows d / z * FOCAL H off centre
const float UNIT = 1.0 / 360.0; // the width unit of lines, in H

uniform float travelled; // how far the stars have come, modulo a whole number of their layouts
uniform float tunnel; // 0 = loose stars, 1 = a formed tube
uniform vec2 sway; // where the far end is, in H from the centre

// How much of the sway a point at depth z follows: none at the eye, all of it at the far end.
float sway_share(float z) {
	return pow(min(z, FAR) / FAR, 1.5);
}

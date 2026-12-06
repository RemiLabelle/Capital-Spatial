shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, skip_vertex_transform;
// The climate effects' sprites that cover what is behind them, such as haze, grit and spray: sprite.gdshaderinc,
// blended by their alpha. SpriteField draws them at priority 5, after the sea, the disc and the wave's water.

#include "res://assets/climate/common/sprite.gdshaderinc"

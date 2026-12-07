shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, skip_vertex_transform;
// The climate effects' sprites that glow, such as sparks and embers: sprite.gdshaderinc, added to what is behind them.
// SpriteField draws them at priority 6, after every other climate layer.

#include "res://assets/climate/common/sprite.gdshaderinc"

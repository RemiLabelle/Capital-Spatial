shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
// The palms' bending material: a hand copy of the fragment of Godot 4.7.2's BaseMaterial3D template (scene_forward
// shader generated for a StandardMaterial3D) for the settings of the material that palm_eve.glb imports, with the one
// addition of vertex(): the palm's lean. The material has no script API that returns its generated shader, so the copy
// is made by hand, and tests/climate_sea_test.gd draws all 45 palms with it at lean 0 against the stock material, byte
// for byte on GL: an engine upgrade that changes the template shows there.
// The settings it copies: per-pixel shading, Burley diffuse, Schlick-GGX specular, back faces culled, opaque; albedo, a
// 64 x 1 strip, times (1, 1, 1); metallic 1 from the blue channel and roughness 1 from the green channel of the ORM
// strip; metallic specular 0.5; emission (1, 1, 1) multiplied by the light strip (the Multiply operator), energy 1;
// texture filter 2 (nearest, with mipmaps), repeating; no normal map, no UV scale or offset.
// The lean (PalmBend) is the world x and z a palm's crown moves for each metre of height: the palm's model-space
// vertices are sheared by it, taken into the palm's own frame, so that the base stays where it is. At lean 0 the shear
// adds exactly nothing.

uniform sampler2D texture_albedo : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D texture_orm : hint_default_white, filter_nearest_mipmap, repeat_enable;
uniform sampler2D texture_emission : source_color, hint_default_black, filter_nearest_mipmap, repeat_enable;

instance uniform vec2 lean = vec2(0.0); // the world's x, z, metres leaned per metre of height

void vertex() {
	vec3 lean_model = (inverse(MODEL_MATRIX) * vec4(lean.x, 0.0, lean.y, 0.0)).xyz;
	VERTEX.xz += lean_model.xz * VERTEX.y;
}

void fragment() {
	vec2 base_uv = UV;
	vec4 albedo_tex = texture(texture_albedo, base_uv);
	ALBEDO = vec3(1.0) * albedo_tex.rgb;

	vec4 orm_tex = texture(texture_orm, base_uv);
	METALLIC = orm_tex.b * 1.0;
	SPECULAR = 0.5;
	ROUGHNESS = orm_tex.g * 1.0;

	vec3 emission_tex = texture(texture_emission, base_uv).rgb;
	EMISSION = (vec3(1.0) * emission_tex) * 1.0;
}

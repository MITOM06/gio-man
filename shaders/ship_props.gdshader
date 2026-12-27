shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Đồ vật trên tàu (thùng, hòm, rương, bao...): ảnh ghép assets/ship/props_*. COLOR = nhuộm / tối trong hốc.

#include "res://shaders/ship_wood.gdshaderinc"

uniform sampler2D atlas_a : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D atlas_n : filter_linear_mipmap_anisotropic;
uniform sampler2D atlas_m : filter_linear_mipmap;

void fragment() {
	vec3 n = two_sided(normalize(NORMAL), VERTEX);
	vec3 m = texture(atlas_m, UV).rgb;
	ALBEDO = texture(atlas_a, UV).rgb * COLOR.rgb;
	AO = m.r;
	AO_LIGHT_AFFECT = 0.3;
	ROUGHNESS = m.g;
	METALLIC = m.b * 0.8;
	SPECULAR = 0.4;
	NORMAL = bump(n, VERTEX, UV, texture(atlas_n, UV).rgb, 1.0);
}

shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// Ruộng ngô, lúa mì (assets/nature/cover/tham_ngo|tham_lua, dựng bằng tools/nature/crop.py).
// Màu đỉnh: r = tối dần về gốc, g = độ mềm (đu theo gió), a = số ngẫu nhiên của từng cây / tấm.

#include "res://shaders/veg.gdshaderinc"

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying float occ;
varying flat float hue;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = max(w.y - root.y, 0.0);
	float g = sin(TIME * 1.3 + w.x * 0.22 + w.z * 0.17) * 0.6 + sin(TIME * 3.1 + w.x * 0.9 + COLOR.a * 6.0) * 0.25;
	w.xz += vec2(0.86, 0.51) * (g + 0.5) * wind * COLOR.g * h * 0.16;
	VERTEX = (w - root) * mat3(MODEL_MATRIX) / dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz);
	occ = COLOR.r;
	hue = hash2(root.xz + COLOR.a);
}

void fragment() {
	vec4 t = texture(tex, UV);
	float lv = max(textureQueryLod(tex, UV).y, 0.0);
	ALPHA = t.a * (1.0 + lv * 0.30);
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	vec3 c = t.rgb * mix(vec3(0.84, 0.88, 0.80), vec3(1.14, 1.06, 0.94), hue) * occ;
	ALBEDO = c;
	ROUGHNESS = 0.68;
	SPECULAR = 0.25;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	BACKLIGHT = c * vec3(1.0, 1.1, 0.5) * 0.5;
	AO = occ;
	AO_LIGHT_AFFECT = 0.25;
}

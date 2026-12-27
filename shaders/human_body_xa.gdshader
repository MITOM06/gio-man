shader_type spatial;
render_mode cull_disabled;
// Thân người nhìn từ xa (vài trăm đỉnh): chỉ màu từng kênh, không ảnh vải, không nếp gấp.
#include "res://shaders/human_chung.gdshaderinc"
#include "res://shaders/human_lop.gdshaderinc"

varying flat ivec2 loai;
varying vec3 rp;

void vertex() {
	int g = int(COLOR.g * 255.0 + 0.5);
	loai = ivec2(int(COLOR.r * 255.0 + 0.5), g & 15);
	rp = CUSTOM0.xyz;
	POSITION = keo_lop(VERTEX, float(g >> 4), MODELVIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	vec4 c = o_mau(loai.x);
	vec4 q = o_so(loai.x);
	v_da = 0.0;
	v_tuyet = 0.0;
	v_f0 = 0.035;
	if (loai.x == 0) {
		v_da = 1.0;
		ALBEDO = textureLod(da_anh, vec3(UV, floor(c.a * 255.0 + 0.5)), 5.0).rgb * c.rgb * 2.0;
		ROUGHNESS = 0.6;
	} else {
		int v = loai.y;
		int w = int(c.a * 255.0 + 0.5);
		if (w > 0) v = w - 1;
		vec3 m = c.rgb;
		if (v == 12 || v == 13) m *= 0.75;
		m = mix(m, m * 1.15 + 0.02, q.r * 0.4);
		m = mix(m, vec3(0.085, 0.062, 0.042), q.g * clamp(0.18 + smoothstep(0.75, 0.05, rp.y) * 0.75, 0.0, 1.0) * 0.8);
		m *= 0.94;
		if (!FRONT_FACING) m = mix(m, o_mau(14).rgb, loai.x == 3 ? 0.85 : 0.0) * 0.62;
		ALBEDO = m;
		ROUGHNESS = R_VAI[v];
		METALLIC = v == 11 ? 0.8 : 0.0;
		v_tuyet = T_VAI[v] * 0.6;
	}
	if (wound > 0.01) ALBEDO = mix(ALBEDO, vec3(0.16, 0.004, 0.002), wounds(rp).y * 0.85);
	SPECULAR = 0.42;
	AO = COLOR.b * 0.9;
	AO_LIGHT_AFFECT = 0.35;
}

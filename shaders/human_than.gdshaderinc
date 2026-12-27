// Thân người và quần áo nhìn gần, dùng chung cho human_body (vải lành) và human_body_rach (RACH: có lỗ thủng, gấu rách).
// Một lưới, một vật liệu cho mọi người: màu, loại vải, độ cũ lấy theo hàng trong bảng màu.
// UV2.x = lớp nếp gấp, UV2.y = mét trên một đơn vị uv, COLOR = (kênh, vải + 16 * thứ tự lớp, che sáng, độ bay theo gió),
// CUSTOM0 = toạ độ lúc đứng nghỉ.
#include "res://shaders/human_chung.gdshaderinc"
#include "res://shaders/human_lop.gdshaderinc"

uniform sampler2DArray nep_anh : filter_linear_mipmap_anisotropic, repeat_disable;
instance uniform float lui = 0.0;        // tốc độ đi tới (m/s): vạt áo, váy tạt ra sau
instance uniform float nhet = 0.0;       // 1 = giấu vạt áo dưới thắt lưng (ngồi trong lỗ xuồng)

varying vec3 rp;
varying flat ivec3 loai;

void vertex() {
	rp = CUSTOM0.xyz;
	int g = int(COLOR.g * 255.0 + 0.5);
	loai = ivec3(int(COLOR.r * 255.0 + 0.5), g & 15, int(UV2.x + 0.5));
	float s = COLOR.a;
	if (s > 0.0) {
		float f = hat * 6.28 + rp.x * 4.0 + rp.y * 3.0;
		float k = 0.010 + min(abs(lui), 6.0) * 0.004;
		VERTEX += s * vec3(sin(TIME * 1.9 + f) * k, abs(lui) * 0.004, sin(TIME * (1.5 + abs(lui) * 0.9) + f * 1.4) * k - lui * 0.016);
	}
	POSITION = keo_lop(VERTEX, float(g >> 4), MODELVIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	float xa = -VERTEX.z;
	float gan = clamp((6.0 - xa) / 3.5, 0.0, 1.0);
	vec3 n = NORMAL;
	vec3 mau;
	float nham = 0.55;
	float kim = 0.0;
	float ao = COLOR.b;
	int k = loai.x;
	v_tuyet = 0.0;
	if (k == 0) {
		v_da = 1.0;
		v_f0 = 0.030;
		mau = da_nguoi(UV, VERTEX, n, nham, gan, 1.0);
	} else {
		v_da = 0.0;
		v_f0 = 0.035;
		vec4 nep = vec4(0.5, 0.5, 1.0, 1.0);
		if (loai.z > 0) nep = texture(nep_anh, vec3(UV, float(loai.z)));
#ifdef RACH
		float r = o_so(k).r;
		float x = texture(vai_anh, vec3(UV * UV2.y * 1.3 + hat * 2.0, 11.0)).b * 2.0 - 1.0;
		float y2 = texture(vai_anh, vec3(UV * UV2.y * 5.5, 11.0)).b * 2.0 - 1.0;
		if (loai.z > 0 && r > 0.45 && k != 7 && nep.a * 0.06 < (r - 0.40) * (0.020 + x * 0.16 + y2 * 0.05)) discard;
		if (nhet > 0.5 && k == 3 && rp.y < 0.97) discard;
#endif
		float tu;
		vai_mac(k, loai.y, UV, UV2.y, nep, nep.a * 0.06, rp, VERTEX, gan, !FRONT_FACING, mau, n, nham, kim, tu);
		v_tuyet = tu;
		ao *= nep.z;
		mau *= mix(1.0, nep.z, 0.45);
	}
	if (wound > 0.01) mau_me(rp, k == 0, mau, nham);
	ALBEDO = mau;
	NORMAL = n;
	ROUGHNESS = nham;
	METALLIC = kim;
	SPECULAR = 0.42;
	AO = ao;
	AO_LIGHT_AFFECT = 0.35;
}

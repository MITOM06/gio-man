shader_type spatial;
render_mode cull_disabled;
// Đầu: mặt (lông mày, râu lún phún, sẹo, chân tóc tô bằng mặt nạ), mắt ướt biết chớp và liếc, môi mấp máy khi nói; mũ dùng chung lưới.
// CUSTOM0.xyz = độ dời lúc nhắm mắt (w = 1: đỉnh nhãn cầu, xyz là tâm mắt), CUSTOM1.xyz = độ dời lúc há miệng.
#include "res://shaders/human_chung.gdshaderinc"

uniform sampler2DArray mat_na : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2DArray mat_anh : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
instance uniform float noi = 0.0;        // 1 = đang nói
instance uniform float nham_mat = 0.0;   // 1 = nhắm hẳn (ngủ, chết)

varying vec3 rp;
varying vec3 mt;
varying flat ivec2 loai;
#include "res://shaders/human_mat.gdshaderinc"
#include "res://shaders/human_lop.gdshaderinc"

void vertex() {
	rp = VERTEX;
	loai = ivec2(int(COLOR.r * 255.0 + 0.5), int(COLOR.g * 255.0 + 0.5));
	mt = vec3(0.0);
	if (CUSTOM0.w > 0.5) {
		vec3 d = VERTEX - CUSTOM0.xyz;
		mt = d;
		vec2 g = liec(TIME, hat);
		d = vec3(d.x + d.z * g.x, d.y + d.z * g.y, d.z - d.x * g.x - d.y * g.y);
		NORMAL = normalize(vec3(NORMAL.x + NORMAL.z * g.x, NORMAL.y + NORMAL.z * g.y, NORMAL.z - NORMAL.x * g.x - NORMAL.y * g.y));
		VERTEX = CUSTOM0.xyz + d;
	} else {
		VERTEX += CUSTOM0.xyz * max(chop(TIME, hat), nham_mat) + CUSTOM1.xyz * noi * mieng(TIME, hat);
	}
	// Mũ nằm ngoài tóc (tóc lớp 3), da và mắt trong cùng.
	POSITION = keo_lop(VERTEX, loai.x == 0 || loai.x == 15 ? 0.0 : 8.0, MODELVIEW_MATRIX, PROJECTION_MATRIX);
}

void fragment() {
	float xa = -VERTEX.z;
	float gan = clamp((3.5 - xa) / 2.2, 0.0, 1.0);
	vec3 n = NORMAL;
	vec3 mau;
	float nham = 0.52;
	float kim = 0.0;
	int k = loai.x;
	v_tuyet = 0.0;
	v_da = 0.0;
	v_f0 = 0.035;
	SPECULAR = 0.42;
	if (k == 0) {
		v_da = 1.0;
		v_f0 = 0.030;
		vec4 t = o_mau(12);
		vec4 q = o_so(12);           // r lớp lông mày, g râu lún phún, b chân tóc, a sẹo
		vec4 s = o_so(0);            // r rám nắng
		// Trán, mũi bóng hơn; mũi, gò má, tai ửng nắng gió.
		float mui = exp(-dot(rp - vec3(0.0, 0.0, 0.130), rp - vec3(0.0, 0.0, 0.130)) / 0.0006);
		vec3 ma3 = vec3(abs(rp.x) - 0.047, rp.y + 0.004, rp.z - 0.090);
		float ma = exp(-dot(ma3, ma3) / 0.0007);
		float tai = smoothstep(0.066, 0.080, abs(rp.x));
		nham = 0.55 - 0.13 * mui - 0.09 * smoothstep(0.05, 0.09, rp.y) * smoothstep(0.06, 0.10, rp.z);
		mau = da_nguoi(UV, VERTEX, n, nham, gan, 1.0);
		mau *= mix(vec3(1.0), vec3(1.10, 0.80, 0.72), clamp(mui + ma * 0.8 + tai * 0.7, 0.0, 1.0) * s.r);
		vec2 w = vec2((UV.x - 0.639249) / 0.356266, 1.0 - ((1.0 - UV.y) - 0.146696) / 0.672938);
		vec4 m = texture(mat_na, vec3(w, floor(q.r * 255.0 + 0.5)));
		mau = mix(mau, t.rgb * 0.42, clamp(m.r * 1.15, 0.0, 0.94));
		mau = mix(mau, mix(t.rgb * 0.45, mau * vec3(0.55, 0.60, 0.66), 0.35), clamp(m.g * q.g * 1.2, 0.0, 0.85));
		mau = mix(mau, t.rgb * 0.40, smoothstep(0.12, 0.75, m.a) * q.b * 0.92);
		float seo = m.b * q.a;
		mau = mix(mau, mau * vec3(1.12, 0.78, 0.74) + vec3(0.05, 0.02, 0.02), smoothstep(0.05, 0.5, seo));
		nham = mix(nham, 0.40, seo);
		if (wound > 0.55) {
			vec2 e = slash(vec3(rp.xy, 1.0), vec2(0.030, 0.070), 1.0, -1.1, (wound - 0.55) * 1.8);
			mau = mix(mau, vec3(0.16, 0.004, 0.002), e.y * 0.85);
			nham = mix(nham, 0.28, e.y);
			mau = mix(mau, vec3(dot(mau, vec3(0.3, 0.5, 0.2))) * vec3(0.95, 1.0, 1.02), (wound - 0.55) * 0.7);
		}
	} else if (k == 15) {
		vec4 c = o_mau(15);
		mau = texture(mat_anh, vec3(UV, floor(c.a * 255.0 + 0.5))).rgb;
		// Mí trên đổ bóng xuống nhãn cầu; lòng trắng không trắng tinh.
		float bong = smoothstep(0.0095, 0.001, mt.y) * smoothstep(-0.015, -0.006, mt.y);
		mau *= vec3(0.80, 0.76, 0.73) * mix(0.42, 1.0, bong);
		nham = 0.06;
		v_f0 = 0.045;
		SPECULAR = 0.7;
	} else {
		float tu;
		vai_mac(k, loai.y, UV, UV2.y, vec4(0.5, 0.5, 1.0, 1.0), 1.0, vec3(0.0, 1.7, 0.0), VERTEX, gan, !FRONT_FACING, mau, n, nham, kim, tu);
		v_tuyet = tu;
	}
	ALBEDO = mau;
	NORMAL = n;
	ROUGHNESS = clamp(nham, 0.05, 1.0);
	METALLIC = kim;
	AO = COLOR.b;
	AO_LIGHT_AFFECT = 0.4;
}

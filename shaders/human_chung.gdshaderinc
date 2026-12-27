// Phần dùng chung của các shader người (thân, đầu, tóc). Xem scripts/human_body.gd và docs trong tools/nguoi/.
// Mỗi người một hàng trong bảng màu `bang` (32 cột RGBA8): cột k = màu kênh k (sRGB) + loại vải thay thế (a);
// cột 16 + k = tham số kênh: r bạc màu / sờn, g bẩn, b mảnh vá, a viền mép.
// Kênh: 0 da, 1 sơ mi, 2 ghi-lê, 3 áo khoác, 4 ve / cổ tay áo, 5 quần, 6 tất, 7 giày, 8 dây da, 9 khăn, 10 mũ, 11 viền,
// 12 tóc, 13 kim loại, 14 lót, 15 mắt.

uniform sampler2D bang : filter_nearest, repeat_disable;
uniform sampler2DArray da_anh : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D da_nm : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2DArray vai_anh : filter_linear_mipmap_anisotropic, repeat_enable;

instance uniform float hang = 0.0;       // hàng trong bảng màu
instance uniform float hat = 0.0;        // số riêng của người này, 0..1
instance uniform float wound = 0.0;      // 0 lành lặn .. 1 gần chết

varying float v_da;       // fragment -> light: 1 = da (ánh sáng lan dưới da)
varying float v_tuyet;    // độ lông tơ của vải
varying float v_f0;

vec3 lin(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

vec4 o_mau(int k) {
	vec4 c = texelFetch(bang, ivec2(k, int(hang + 0.5)), 0);
	return vec4(lin(c.rgb), c.a);
}

vec4 o_so(int k) {
	return texelFetch(bang, ivec2(16 + k, int(hang + 0.5)), 0);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Khung tiếp tuyến dựng từ đạo hàm màn hình (lưới không mang tiếp tuyến). m.xy theo chiều tăng của u và v.
vec3 nghieng(vec3 n, vec3 p, vec2 uv, vec2 m) {
	vec3 a = dFdx(p);
	vec3 b = dFdy(p);
	vec2 c = dFdx(uv);
	vec2 d = dFdy(uv);
	vec3 bp = cross(b, n);
	vec3 ap = cross(n, a);
	vec3 t = bp * c.x + ap * d.x;
	vec3 s = bp * c.y + ap * d.y;
	float k = max(dot(t, t), dot(s, s));
	if (k < 1e-20) return n;
	k = inversesqrt(k) * (dot(cross(a, b), n) < 0.0 ? -1.0 : 1.0);
	return normalize(n * sqrt(max(1.0 - dot(m, m), 0.05)) + (t * m.x + s * m.y) * k);
}

const float O_VAI[14] = {0.30, 0.34, 0.55, 0.60, 0.26, 0.40, 0.16, 0.42, 0.45, 0.30, 0.17, 0.30, 0.16, 0.34};
const float G_VAI[14] = {0.9, 0.9, 0.55, 0.8, 1.0, 0.8, 0.9, 0.9, 0.45, 1.2, 0.9, 0.35, 0.8, 0.9};
const float R_VAI[14] = {0.92, 0.95, 0.48, 0.68, 0.95, 0.80, 0.92, 0.62, 0.90, 0.95, 0.72, 0.34, 0.90, 0.92};
const float T_VAI[14] = {0.10, 0.42, 0.0, 0.05, 0.10, 1.10, 0.38, 0.12, 0.40, 0.75, 0.0, 0.0, 0.10, 0.10};

// Vết thương (toạ độ lúc đứng nghỉ, tay dang ngang).
// Một vết chém: c = tâm (x, y), mặt trước / sau (side), a = góc nghiêng, k = độ nặng 0..1.
// Trả về x = lõi vết rách, y = máu thấm và chảy xuống quanh đó.
vec2 slash(vec3 p, vec2 c, float side, float a, float k) {
	if (k <= 0.0 || p.z * side < 0.0) return vec2(0.0);
	vec2 d = p.xy - c;
	vec2 u = vec2(cos(a), sin(a));
	float along = dot(d, u);
	float across = dot(d, vec2(-u.y, u.x));
	float jag = (vnoise(p.xy * 90.0) - 0.5) * 0.012;
	float len = 0.035 + 0.055 * k;
	float core = (1.0 - smoothstep(0.55, 1.0, length(vec2(along / len, (across + jag) / (0.005 + 0.010 * k)))));
	float blot = 1.0 - smoothstep(0.45, 1.0, length(d + jag * 3.0) / (0.04 + 0.11 * k) + (vnoise(p.xy * 38.0) - 0.5) * 0.7);
	// Máu chảy thành vệt xuống dưới.
	float below = c.y - p.y;
	float drip = step(0.0, below) * (1.0 - smoothstep(0.04, 0.06 + 0.30 * k, below))
		* (1.0 - smoothstep(0.004, 0.011, abs(d.x + (vnoise(vec2(p.y * 30.0, c.x * 50.0)) - 0.5) * 0.03)));
	return vec2(core, max(blot, drip));
}

vec2 wounds(vec3 p) {
	// Vết sau xuất hiện khi mất máu thêm; vết cũ to dần.
	vec2 w = slash(p, vec2(0.07, 1.36), 1.0, -0.7, (wound - 0.08) * 1.6);
	w = max(w, slash(p, vec2(0.36, 1.42), 1.0, 1.2, (wound - 0.18) * 1.6));
	w = max(w, slash(p, vec2(-0.11, 0.76), 1.0, 0.5, (wound - 0.30) * 1.7));
	w = max(w, slash(p, vec2(-0.05, 1.10), 1.0, 0.2, (wound - 0.42) * 1.9));
	w = max(w, slash(p, vec2(0.03, 1.30), -1.0, 0.9, (wound - 0.35) * 1.6));
	w = max(w, slash(p, vec2(-0.56, 1.41), 1.0, -0.3, (wound - 0.55) * 2.2));
	w = max(w, slash(p, vec2(0.035, 1.675), 1.0, -1.1, (wound - 0.62) * 2.2));
	w = max(w, slash(p, vec2(0.12, 0.42), 1.0, 1.0, (wound - 0.72) * 3.0));
	return w;
}

void mau_me(vec3 p, bool da, inout vec3 mau, inout float nham) {
	vec2 w = wounds(p);
	mau = mix(mau, vec3(0.16, 0.004, 0.002), w.y * 0.88);
	mau = mix(mau, vec3(0.035, 0.0, 0.0), w.x);
	nham = mix(nham, 0.28, max(w.x, w.y));
	if (da) mau = mix(mau, vec3(dot(mau, vec3(0.3, 0.5, 0.2))) * vec3(0.95, 1.0, 1.02), max(wound - 0.55, 0.0) * 0.7);
}

// Da: ảnh da + sắc riêng của người, lỗ chân lông, bụi bẩn. uv đã lật trục V.
vec3 da_nguoi(vec2 uv, vec3 vp, inout vec3 n, inout float nham, float gan, float lo) {
	vec4 s = o_mau(0);
	vec4 q = o_so(0);
	vec3 c = texture(da_anh, vec3(uv, floor(s.a * 255.0 + 0.5))).rgb * s.rgb * 2.0;
	vec3 m = texture(da_nm, uv).xyz * 2.0 - 1.0;
	vec2 g = vec2(m.x, -m.y) * 0.8;
	if (gan > 0.0) {
		vec4 l = texture(vai_anh, vec3(uv * 42.0, 2.0));
		g += (l.xy * 2.0 - 1.0) * vec2(1.0, -1.0) * 0.20 * gan * lo;
		nham += (l.z * 2.0 - 1.0) * -0.10 * gan;
	}
	n = nghieng(n, vp, uv, g);
	float b = texture(vai_anh, vec3(uv * 3.0 + hat * 7.0, 11.0)).b * 2.0 - 1.0;
	c = mix(c, vec3(0.10, 0.075, 0.05), clamp(q.g * (0.35 + b * 2.2), 0.0, 0.75));
	return c;
}

// Vải, da thuộc, kim loại trên một kênh.
void vai_mac(int k, int v, vec2 uv, float met, vec4 nep, float bien, vec3 rp, vec3 vp, float gan, bool sau,
		out vec3 mau, inout vec3 n, out float nham, out float kim, out float tuyet) {
	vec4 c = o_mau(k);
	vec4 q = o_so(k);
	int w = int(c.a * 255.0 + 0.5);
	if (w > 0) v = w - 1;
	vec2 um = uv * met;
	mau = c.rgb;
	kim = v == 11 ? 0.92 : 0.0;
	// Viền mép: dải khác màu ôm gấu áo, cổ tay, vành mũ.
	float vien = q.a > 0.02 ? smoothstep(q.a * 0.05 + 0.0008, q.a * 0.05 - 0.0008, bien) : 0.0;
	if (vien > 0.5) {
		vec4 t = o_mau(11);
		mau = t.rgb;
		int tv = int(t.a * 255.0 + 0.5);
		v = tv > 0 ? tv - 1 : 11;
		kim = v == 11 ? 0.85 : 0.0;
	}
	vec4 t = texture(vai_anh, vec3(um / O_VAI[v], float(v)));
	float on = texture(vai_anh, vec3(um * 0.9 + hat * 5.0, 11.0)).b * 2.0 - 1.0;
	float to = texture(vai_anh, vec3(um * 0.16 + hat * 3.0 + float(k) * 0.13, 11.0)).b * 2.0 - 1.0;
	mau *= mix(1.0, t.z * 2.0, 0.9);
	nham = clamp(R_VAI[v] * mix(1.0, 0.7 + t.w * 0.36, 0.6), 0.05, 1.0);
	tuyet = T_VAI[v];
	vec2 g = nep.xy * 2.0 - 1.0 + (t.xy * 2.0 - 1.0) * vec2(1.0, -1.0) * G_VAI[v] * mix(0.35, 1.0, gan);
	// Bạc màu ở chỗ gồ, sờn mép; bẩn nhiều phía dưới.
	float son = q.r * clamp(0.30 + to * 3.0 + (nep.z - 0.80) * 0.8, 0.0, 1.0);
	float l = dot(mau, vec3(0.3, 0.55, 0.15));
	mau = mix(mau, mix(vec3(l), mau, 0.55) * 1.25 + 0.035, son * (v == 11 ? 0.2 : 0.8));
	mau = mix(mau, mau * 1.5 + 0.05, q.r * smoothstep(0.006, 0.0, bien + on * 0.004) * (v == 11 ? 0.0 : 0.7));
	if (q.b > 0.01 && v != 11 && v != 10) {      // mảnh vá khâu tay
		vec2 o = um * 4.2 + hat * 31.0;
		vec2 i = floor(o);
		if (hash(i + 3.7) < q.b * 0.45) {
			vec2 f = fract(o) - 0.5 + (vec2(hash(i), hash(i + 9.1)) - 0.5) * 0.25;
			vec2 r = vec2(0.20, 0.16) + 0.10 * vec2(hash(i + 1.3), hash(i + 5.5));
			float d = max(abs(f.x) - r.x, abs(f.y) - r.y) + on * 0.03;
			float tr = smoothstep(0.012, -0.012, d);
			vec3 va = mix(mau, mix(vec3(0.24, 0.20, 0.15), mau.brg, 0.35) * (0.7 + 0.7 * hash(i + 2.2)), 0.65);
			mau = mix(mau, va * t.z * 2.0, tr);
			float ch = smoothstep(0.022, 0.012, abs(d + 0.035)) * step(0.45, fract((f.x + f.y) * 13.0));
			mau = mix(mau, vec3(0.03), ch * 0.6 * gan);
			mau *= 1.0 - 0.45 * smoothstep(0.03, 0.0, abs(d));
		}
	}
	float be = q.g * clamp(0.18 + to * 2.6 + on * 0.6 + smoothstep(0.75, 0.05, rp.y) * 0.75, 0.0, 1.0);
	mau = mix(mau, vec3(0.085, 0.062, 0.042) * (0.7 + l), be * 0.85);
	nham = mix(nham, 0.96, be * 0.7);
	kim *= 1.0 - be;
	if (gan > 0.0 && v != 11 && v != 9 && v != 10 && vien < 0.5) {      // đường may dọc mép
		float d = abs(bien - 0.0075);
		mau *= 1.0 - 0.35 * gan * smoothstep(0.0016, 0.0, d);
		mau = mix(mau, mau * 1.35 + 0.02, gan * smoothstep(0.0007, 0.0003, d) * step(0.4, fract((um.x + um.y) * 210.0)));
	}
	if (sau) {
		mau = mix(mau, o_mau(14).rgb, k == 3 ? 0.85 : 0.0) * 0.62;
		g *= 0.6;
	}
	n = nghieng(n, vp, uv, clamp(g, -0.85, 0.85));
}

// Ánh sáng: da để ánh sáng lan qua ranh giới sáng tối (kênh đỏ lan xa hơn), vải có lông tơ bắt sáng ở rìa.
void light() {
	float nl = dot(NORMAL, LIGHT);
	float nv = max(dot(NORMAL, VIEW), 1e-3);
	vec3 w = mix(vec3(0.06), vec3(0.36, 0.13, 0.07), v_da);
	vec3 d = clamp((nl + w) / ((1.0 + w) * (1.0 + w)), 0.0, 1.0);
	d += v_tuyet * pow(1.0 - nv, 3.0) * clamp((nl + 0.3) / 1.3, 0.0, 1.0) * 0.9;
	DIFFUSE_LIGHT += d * ATTENUATION * LIGHT_COLOR / PI;
	if (nl > 0.0) {
		vec3 h = normalize(VIEW + LIGHT);
		float nh = max(dot(NORMAL, h), 0.0);
		float lh = max(dot(LIGHT, h), 0.0);
		float a = max(ROUGHNESS * ROUGHNESS, 0.004);
		float a2 = a * a;
		float e = nh * nh * (a2 - 1.0) + 1.0;
		float dd = a2 / (PI * e * e);
		if (v_da > 0.5) {                      // lớp dầu mỏng trên da
			float b2 = 0.0144;
			float e2 = nh * nh * (b2 - 1.0) + 1.0;
			dd = mix(dd, b2 / (PI * e2 * e2), 0.10);
		}
		float vis = 0.5 / max(mix(2.0 * nl * nv, nl + nv, a), 1e-3);
		vec3 f0 = mix(vec3(v_f0), ALBEDO, METALLIC);
		vec3 f = f0 + (1.0 - f0) * pow(1.0 - lh, 5.0);
		SPECULAR_LIGHT += dd * vis * nl * f * ATTENUATION * LIGHT_COLOR * SPECULAR_AMOUNT;
	}
}

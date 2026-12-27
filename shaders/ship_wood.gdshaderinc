// Phần dùng chung cho mọi thứ bằng gỗ, sắt, dây trên tàu (AJ4). Ảnh ở assets/ship/ (tools/ship_assets.gd):
// board_* = 8 tấm ván thật xếp hàng, thớ chạy theo U; màu là TỈ LỆ so với trung bình (0,5 = 1,0) nên nhân được với
// màu riêng của từng tàu. masks: R = sơn tróc, G = gỉ, B = hà bám.

uniform sampler2D board_a : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D board_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D masks : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// Pháp tuyến mặt thật của tam giác (theo màn hình), quay về phía mắt.
vec3 face_normal(vec3 vpos) {
	vec3 g = cross(dFdx(vpos), dFdy(vpos));
	float l = length(g);
	g = l > 1e-12 ? g / l : vec3(0.0, 0.0, 1.0);
	return dot(g, vpos) > 0.0 ? -g : g;
}

// Pháp tuyến đỉnh, lật lại nếu quay lưng về mắt (mặt dựng không cần đúng chiều quấn).
vec3 two_sided(vec3 n, vec3 vpos) {
	return dot(n, face_normal(vpos)) < 0.0 ? -n : n;
}

// Khung tiếp tuyến dựng từ đạo hàm UV: mesh khỏi phải mang tangent.
mat3 uv_frame(vec3 n, vec3 vpos, vec2 uv) {
	vec3 dp1 = dFdx(vpos);
	vec3 dp2 = dFdy(vpos);
	vec2 d1 = dFdx(uv);
	vec2 d2 = dFdy(uv);
	vec3 a = cross(dp2, n);
	vec3 b = cross(n, dp1);
	vec3 t = a * d1.x + b * d2.x;
	vec3 s = a * d1.y + b * d2.y;
	float k = inversesqrt(max(max(dot(t, t), dot(s, s)), 1e-20));
	return mat3(t * k, s * k, n);
}

vec3 bump(vec3 n, vec3 vpos, vec2 uv, vec3 tx, float depth) {
	vec3 m = tx * 2.0 - 1.0;
	m.z = sqrt(max(1.0 - dot(m.xy, m.xy), 0.05));      // ảnh pháp tuyến nén hai kênh, không có kênh lam
	m.xy *= depth;
	// Hướng Y của ảnh pháp tuyến OpenGL ngược chiều V.
	m.y = -m.y;
	return normalize(uv_frame(n, vpos, uv) * m);
}

struct Board {
	vec3 col;      // tỉ lệ màu quanh 1,0
	vec3 nrm;      // ảnh pháp tuyến (0..1)
	float seam;    // 1 = khe trám giữa hai ván
	float rnd;     // số riêng của tấm
	float lip;     // gờ sáng trên / tối dưới mỗi tấm
	float end;     // m tới đầu tấm
};

// q = (dọc thớ, ngang thớ) theo mét; w = bề ngang ván, len = chiều dài một tấm, gap = nửa khe (m).
Board plank(vec2 q, float w, float len, float gap, float pxu, float pxv) {
	Board b;
	float v = q.y / w;
	float row = floor(v);
	float fv = v - row;
	float u = q.x / len + hash21(vec2(row, 3.7));
	float cell = floor(u);
	b.rnd = hash21(vec2(row + 17.0, cell));
	float pick = floor(hash21(vec2(cell + 5.0, row)) * 8.0);
	vec2 at = vec2(q.x * 0.27 + b.rnd * 7.3, (pick + 0.04 + 0.92 * fv) * 0.125);
	vec2 gx = vec2(dFdx(q.x) * 0.27, dFdx(v) * 0.115);
	vec2 gy = vec2(dFdy(q.x) * 0.27, dFdy(v) * 0.115);
	b.col = textureGrad(board_a, at, gx, gy).rgb * 2.0;
	b.nrm = textureGrad(board_n, at, gx, gy).rgb;
	float dv = min(fv, 1.0 - fv) * w;
	b.end = min(fract(u), 1.0 - fract(u)) * len;
	// Nhìn xa: khe nhỏ hơn một điểm ảnh thì nhạt dần theo tỉ lệ, không nhấp nháy.
	float sv = (1.0 - smoothstep(gap, gap + max(pxv, gap * 0.6), dv)) * min(1.0, gap * 2.5 / max(pxv, 1e-5));
	float su = (1.0 - smoothstep(gap, gap + max(pxu, gap * 0.6), b.end)) * min(1.0, gap * 2.5 / max(pxu, 1e-5));
	b.seam = max(sv, su);
	b.lip = (smoothstep(0.80, 0.97, fv) - (1.0 - smoothstep(0.03, 0.22, fv))) * (1.0 - smoothstep(0.02, 0.10, pxv));
	return b;
}

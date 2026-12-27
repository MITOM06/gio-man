#[compute]
#version 450
// Mây có khối trên nửa bầu trời (ánh xạ bát diện), vẽ dần từng mảng vuông mỗi khung rồi mới thay ảnh cũ (scripts/atmos.gd).
// rgb = sáng của mây (đã nhân độ che), a = phần trời còn lọt qua.
#include "khi_quyen.glslinc"
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform restrict writeonly image2D dst;
layout(set = 0, binding = 1) uniform sampler3D noise3;
layout(set = 0, binding = 2) uniform sampler2D wx_tex;
layout(set = 0, binding = 3) uniform sampler2D dome_tex;
layout(set = 0, binding = 4, std140) uniform U {
	vec4 sun_dir;     // hướng tới nguồn sáng (mặt trời, đêm là trăng); w = số bước tia
	vec4 sun_col;     // sáng nguồn ở cao độ mây (đơn vị light_energy); w = góc xoay nhiễu
	vec4 amb_top;     // ánh trời chiếu xuống mây; w = độ dày hơi nước ở xa (km, càng nhỏ càng mau tan)
	vec4 amb_bot;     // ánh hắt từ mặt biển lên đáy mây; w chưa dùng
	vec4 cover;       // x phủ mây tích 0..1, y phủ mây ti, z giông 0..1, w cao độ đáy (km)
	vec4 wind;        // xy dời mảng mây (ô ảnh), zw dời mây ti
	vec4 shape;       // x bề dày lớp (km), y cỡ ô ảnh thời tiết (km), z tần số nhiễu 3D (1/km), w hệ số che sáng (1/km)
} u;
layout(push_constant, std430) uniform P { ivec4 tile; } pc;   // xy gốc mảng, z số thứ tự ảnh (đổi nhiễu), w chưa dùng

float remap01(float x, float a) {
	return clamp((x - a) / max(1.0 - a, 1e-4), 0.0, 1.0);
}

// Độ phủ tại chỗ (0 trống .. 1 đặc) theo ảnh thời tiết; R của ảnh trải đều 0..1 nên ngưỡng = phần trời có mây.
float coverage(vec2 xz) {
	vec2 uv = xz / u.shape.y + u.wind.xy;
	vec4 w = textureLod(wx_tex, uv, 1.0);
	float g = textureLod(wx_tex, uv * 2.7 + vec2(0.31, 0.17), 1.0).g;
	float n = w.r * 0.80 + g * 0.20;
	float c = u.cover.x;
	return smoothstep(1.0 - c, 1.0 - c + mix(0.26, 0.55, c), n);
}

float density(vec3 p, float h, bool fine) {
	// h: 0 đáy .. 1 đỉnh lớp
	float cv = coverage(p.xz);
	if (cv <= 0.002) {
		return 0.0;
	}
	// Đáy phẳng, đỉnh vồng: chỗ phủ dày thì mây cao hơn; càng lên cao càng thu hẹp để không thành cột thẳng đứng.
	float top = mix(0.20, 1.0, cv * (0.35 + 0.65 * cv));
	float hn = h / top;
	if (hn >= 1.0) {
		return 0.0;
	}
	float prof = smoothstep(0.0, 0.08, h) * sqrt(1.0 - hn);
	vec3 q = p * u.shape.z;
	q.xz += u.wind.xy * u.shape.y * u.shape.z;
	q.y *= 1.25;
	float b = textureLod(noise3, q, 0.0).r;
	float want = clamp(cv * 1.25, 0.0, 1.0) * smoothstep(0.02, 0.22, cv) * prof;
	float d = remap01(b, 1.0 - want);
	if (d <= 0.0) {
		return 0.0;
	}
	if (fine) {
		vec3 q2 = q * 3.3 + vec3(0.0, u.wind.x * 9.0, 0.0);
		float e = textureLod(noise3, q2, 0.0).r * 0.62 + textureLod(noise3, q2 * 2.9 + 0.37, 0.0).g * 0.38;
		// Chân mây xơ, đỉnh mây sùi tròn như bông cải.
		float er = mix(e, 1.0 - e, clamp(h * 5.0, 0.0, 1.0));
		d = remap01(d, er * 0.62 * (1.0 - smoothstep(0.35, 0.95, d)));
	}
	return min(d * 1.8, 1.0);
}

float hg(float c, float g) {
	return (1.0 - g * g) / (4.0 * PI * pow(max(1.0 + g * g - 2.0 * g * c, 1e-4), 1.5));
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float shell(float dy, float h) {
	return -RG * dy + sqrt(RG * RG * dy * dy + 2.0 * RG * h + h * h);
}

void main() {
	ivec2 id = ivec2(gl_GlobalInvocationID.xy) + pc.tile.xy;
	vec2 sz = vec2(imageSize(dst));
	vec3 dir = hemi_dir((vec2(id) + 0.5) / sz);
	dir.y = max(dir.y, 0.002);
	vec3 L = vec3(0.0);
	float T = 1.0;
	float mu = dot(dir, u.sun_dir.xyz);
	float haze_km = u.amb_top.w;
	vec3 dome = textureLod(dome_tex, dome_uv(dir), 0.0).rgb;

	// ---- Mây tích ----
	float h0 = u.cover.w;
	float th = u.shape.x;
	float t0 = shell(dir.y, h0);
	float t1 = min(shell(dir.y, h0 + th), t0 + 14.0);
	float far_k = exp(-t0 / haze_km);
	if (u.cover.x > 0.01 && far_k > 0.015) {
		// Bước dài qua khoảng trống, chạm mây thì lùi lại rồi bước ngắn: viền mây nét mà không tốn.
		float fine = (0.030 + 0.0011 * t0) * (40.0 / u.sun_dir.w);
		float big = fine * 4.0;
		float sig = u.shape.w;
		float jit = hash(vec2(id) + float(pc.tile.z) * 17.31);
		float t = t0 + big * jit;
		bool in_cloud = false;
		int miss = 0;
		int N = int(u.sun_dir.w) * 2;
		// Tán xạ nhiều lần gần đúng: ba tầng pha càng lúc càng đều và càng ít bị che.
		float ph0 = mix(hg(mu, 0.72), hg(mu, -0.18), 0.42);
		float ph1 = mix(hg(mu, 0.36), hg(mu, -0.09), 0.42);
		float ph2 = hg(mu, 0.12);
		for (int i = 0; i < N && t < t1; i++) {
			vec3 p = dir * t;
			float alt = p.y + dot(p.xz, p.xz) / (2.0 * RG) - h0;
			float h = alt / th;
			float d = density(p, h, in_cloud);
			if (!in_cloud) {
				if (d > 0.0) {
					in_cloud = true;
					miss = 0;
					t = max(t - big + fine * jit, t0);
				} else {
					t += big;
				}
				continue;
			}
			if (d <= 0.002) {
				if (++miss > 6) {
					in_cloud = false;
				}
				t += fine;
				continue;
			}
			miss = 0;
			// Đi về phía nguồn sáng xem bị che bao nhiêu.
			float od = 0.0;
			float s = u.cover.z > 0.5 ? 0.16 : 0.035;
			vec3 lp = p;
			// Giông: mây dày kín, vài bước là hết sáng, nên bước dài hơn và chỉ ba bước.
			int K = u.cover.z > 0.5 ? 3 : 6;
			for (int k = 0; k < K; k++) {
				lp += u.sun_dir.xyz * s;
				float lh = (lp.y + dot(lp.xz, lp.xz) / (2.0 * RG) - h0) / th;
				if (lh > 1.0 || lh < 0.0) {
					break;
				}
				od += density(lp, lh, k < 3) * s;
				s *= 1.8;
			}
			od *= sig;
			vec3 sun = u.sun_col.rgb * PI * (ph0 * exp(-od) + 0.70 * ph1 * exp(-od * 0.30) + 0.52 * ph2 * exp(-od * 0.08));
			// Rìa mỏng ít tán xạ ngược nên hơi tối ("bột"), nhìn ra bướu mây.
			sun *= mix(1.0, 1.0 - exp(-d * sig * 0.10), 0.5 * clamp(1.0 - mu, 0.0, 1.0));
			vec3 amb = mix(u.amb_bot.rgb, u.amb_top.rgb, clamp(h * 1.2 + 0.25, 0.0, 1.0)) * mix(0.55, 1.15, clamp(h * 1.5, 0.0, 1.0));
			float ext = d * sig;
			float st = exp(-ext * fine);
			L += T * (sun + amb) * (1.0 - st);
			T *= st;
			if (T < 0.01) {
				T = 0.0;
				break;
			}
			t += fine;
		}
		// Càng xa càng chìm vào hơi nước: mây ngả màu trời phía sau rồi tan hẳn.
		L = mix(dome * (1.0 - T), L, sqrt(far_k));
		float keep = smoothstep(0.015, 0.12, far_k);
		L *= keep;
		T = mix(1.0, T, keep);
	}

	// ---- Mây ti cao 8 km: mỏng, kéo sợi ----
	if (u.cover.y > 0.01 && T > 0.01) {
		float tc = shell(dir.y, 8.0);
		vec2 xz = dir.xz * tc;
		float n = textureLod(wx_tex, xz / 46.0 + u.wind.zw, 0.0).b;
		float n2 = textureLod(wx_tex, xz.yx / 17.0 + u.wind.wz * 2.0 + 0.4, 0.0).g;
		float c = smoothstep(1.0 - u.cover.y, 1.55 - u.cover.y * 0.6, n * 0.75 + n2 * 0.25);
		c *= 0.62 * exp(-tc / 70.0);
		float ph = mix(hg(mu, 0.75), hg(mu, 0.05), 0.55);
		vec3 ci = u.sun_col.rgb * PI * ph * 1.25 + u.amb_top.rgb * 0.55;
		L += T * c * ci;
		T *= 1.0 - c * 0.55;
	}
	imageStore(dst, id, vec4(L, T));
}

#[compute]
#version 450
// Màu vòm trời quang (chưa có mây) nhìn từ mặt biển: nắng + trăng. 256 x 128, tính mỗi khung (rẻ).
#include "khi_quyen.glslinc"
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform restrict writeonly image2D dst;
layout(set = 0, binding = 1) uniform sampler2D trans_tex;
layout(set = 0, binding = 2) uniform sampler2D multi_tex;
layout(push_constant, std430) uniform P {
	vec4 sun;        // xyz hướng tới mặt trời, w = cường độ (đã nhân phơi sáng)
	vec4 moon;       // xyz hướng tới trăng, w = cường độ
	vec4 night;      // rgb màu nền trời đêm, w = độ ẩm (haze)
	vec4 tint;       // rgb nhân cuối (chỉnh màu), w chưa dùng
} pc;

vec3 scatter(vec3 dir, vec3 sun, float E) {
	if (E <= 0.0) {
		return vec3(0.0);
	}
	float r = RG + 0.05;
	float mu = dir.y;
	float g = to_ground(r, mu);
	float d = g >= 0.0 ? g : to_top(r, mu);
	float c = dot(dir, sun);
	float pr = 3.0 / (16.0 * PI) * (1.0 + c * c);
	const float G = 0.78;
	float pm = 3.0 / (8.0 * PI) * ((1.0 - G * G) * (1.0 + c * c)) / ((2.0 + G * G) * pow(1.0 + G * G - 2.0 * G * c, 1.5));
	vec3 L = vec3(0.0);
	vec3 tr = vec3(1.0);
	float tp = 0.0;
	const int N = 28;
	for (int i = 0; i < N; i++) {
		float k = float(i + 1) / float(N);
		float t1 = d * k * k;
		float dt = t1 - tp;
		vec3 p = vec3(0.0, r, 0.0) + dir * (tp + dt * 0.5);
		tp = t1;
		float rr = length(p);
		vec3 rs; float ms; vec3 ext;
		medium(rr - RG, pc.night.w, rs, ms, ext);
		float mu_s = dot(p, sun) / rr;
		vec3 ts = textureLod(trans_tex, trans_uv(rr, mu_s), 0.0).rgb;
		vec3 psi = textureLod(multi_tex, vec2(mu_s * 0.5 + 0.5, (rr - RG) / (RT - RG)) * (31.0 / 32.0) + 0.5 / 32.0, 0.0).rgb;
		vec3 S = (rs * pr + ms * pm) * ts + (rs + ms) * psi;
		vec3 st = exp(-ext * dt);
		L += tr * S * (1.0 - st) / ext;
		tr *= st;
	}
	return L * E;
}

void main() {
	ivec2 id = ivec2(gl_GlobalInvocationID.xy);
	vec3 dir = dome_dir((vec2(id) + 0.5) / vec2(imageSize(dst)));
	// Dưới chân trời: giữ màu chân trời (biển xa tan vào hơi nước), chỗ khác shader trời / biển tự lo.
	dir.y = max(dir.y, 0.0015);
	dir = normalize(dir);
	vec3 L = scatter(dir, pc.sun.xyz, pc.sun.w) + scatter(dir, pc.moon.xyz, pc.moon.w) * vec3(0.80, 0.92, 1.12);
	// Trời đêm: nền xanh thẫm, chân trời sáng hơn đỉnh.
	L += pc.night.rgb * mix(1.0, 2.1, pow(1.0 - dir.y, 4.0));
	imageStore(dst, id, vec4(L * pc.tint.rgb, 1.0));
}

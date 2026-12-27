#[compute]
#version 450
// Phần sáng do tán xạ nhiều lần (32 x 32: góc mặt trời x độ cao). Tính cùng lúc với bảng truyền sáng.
#include "khi_quyen.glslinc"
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform restrict writeonly image2D dst;
layout(set = 0, binding = 1) uniform sampler2D trans_tex;
layout(push_constant, std430) uniform P { float haze; float a; float b; float c; } pc;

void main() {
	ivec2 id = ivec2(gl_GlobalInvocationID.xy);
	vec2 uv = vec2(id) / (vec2(imageSize(dst)) - 1.0);
	float mu_s = uv.x * 2.0 - 1.0;
	float r = RG + 0.02 + uv.y * (RT - RG - 0.1);
	vec3 sun = vec3(sqrt(max(0.0, 1.0 - mu_s * mu_s)), mu_s, 0.0);
	vec3 L = vec3(0.0);
	vec3 F = vec3(0.0);
	const int N = 8;
	for (int i = 0; i < N; i++) {
		for (int j = 0; j < N; j++) {
			float mu = 1.0 - 2.0 * (float(i) + 0.5) / float(N);
			float ph = 2.0 * PI * (float(j) + 0.5) / float(N);
			vec3 dir = vec3(sqrt(1.0 - mu * mu) * cos(ph), mu, sqrt(1.0 - mu * mu) * sin(ph));
			float g = to_ground(r, mu);
			float d = g >= 0.0 ? g : to_top(r, mu);
			vec3 tr = vec3(1.0);
			const int M = 20;
			for (int k = 0; k < M; k++) {
				vec3 p = vec3(0.0, r, 0.0) + dir * d * (float(k) + 0.5) / float(M);
				float rr = length(p);
				vec3 rs; float ms; vec3 ext;
				medium(rr - RG, pc.haze, rs, ms, ext);
				vec3 sc = rs + ms;
				vec3 ts = textureLod(trans_tex, trans_uv(rr, dot(p, sun) / rr), 0.0).rgb;
				vec3 st = exp(-ext * d / float(M));
				L += tr * sc * ts / (4.0 * PI) * (1.0 - st) / ext;
				F += tr * sc * (1.0 - st) / ext;
				tr *= st;
			}
			if (g >= 0.0) {
				vec3 p = vec3(0.0, r, 0.0) + dir * d;
				float m0 = dot(p, sun) / length(p);
				L += tr * textureLod(trans_tex, trans_uv(RG + 0.01, m0), 0.0).rgb * max(m0, 0.0) * 0.12 / PI;
			}
		}
	}
	L /= float(N * N);
	F /= float(N * N);
	imageStore(dst, id, vec4(L / (1.0 - F), 1.0));
}

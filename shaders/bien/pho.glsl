#[compute]
#version 450
// Phổ sóng gió lúc đầu (chạy một lần): đuôi Phillips k^-4, toả quanh hướng gió. xy = h0(k), zw = liên hợp h0(-k).
#include "song.glslinc"
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba32f, set = 0, binding = 0) uniform restrict writeonly image2DArray dst;
layout(push_constant, std430) uniform P {
	vec4 size;      // cạnh ô lặp (m) của từng lớp
	vec4 cut;       // bước sóng (m): lớp i lấy từ cut[i+1] tới cut[i]
	vec2 wind;      // hướng gió (xz)
	float a; float b;
} pc;

vec2 h0(ivec2 id, int c) {
	vec2 k = wave_k(id, pc.size[c]);
	float kl = length(k);
	if (kl < 2.0 * PI / pc.cut[c] || kl >= 2.0 * PI / pc.cut[c + 1]) {
		return vec2(0.0);
	}
	uint s = uint(id.x) * 1973u + uint(id.y) * 9277u + uint(c) * 26699u + 911u;
	pcg(s);
	float r = sqrt(-2.0 * log(rnd(s)));
	float th = 2.0 * PI * rnd(s);
	float co = dot(k / kl, pc.wind);
	float dir = (co > 0.0 ? 0.80 * (2.0 / PI) * co * co : 0.0) + 0.20 / (2.0 * PI);
	float dk = 2.0 * PI / pc.size[c];
	float S = 0.5 * 0.0081 / (kl * kl * kl * kl) * dir;
	return r * vec2(cos(th), sin(th)) * sqrt(S * dk * dk * 0.5) * 0.70710678;
}

void main() {
	ivec3 id = ivec3(gl_GlobalInvocationID);
	vec2 a = h0(id.xy, id.z);
	vec2 b = h0(ivec2((N - id.x) % N, (N - id.y) % N), id.z);
	imageStore(dst, id, vec4(a, b.x, -b.y));
}

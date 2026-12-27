#[compute]
#version 450
// Bảng truyền sáng của khí quyển (nắng còn lại bao nhiêu khi xuyên tới độ cao h theo góc mu). Tính lại khi độ ẩm đổi.
#include "khi_quyen.glslinc"
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform restrict writeonly image2D dst;
layout(push_constant, std430) uniform P { float haze; float a; float b; float c; } pc;

void main() {
	ivec2 id = ivec2(gl_GlobalInvocationID.xy);
	vec2 sz = vec2(imageSize(dst));
	vec2 uv = (vec2(id) + 0.5) / sz;
	float s = uv.x * 2.0 - 1.0;
	float mu = sign(s) * pow(abs(s), 2.5);
	float r = RG + uv.y * uv.y * (RT - RG);
	vec3 od = vec3(0.0);
	float d = to_top(r, mu);
	if (to_ground(r, mu) >= 0.0) {
		od = vec3(1e3);
	} else {
		const int N = 40;
		for (int i = 0; i < N; i++) {
			float t = d * (float(i) + 0.5) / float(N);
			vec3 rs; float ms; vec3 ext;
			medium(sqrt(r * r + t * t + 2.0 * r * mu * t) - RG, pc.haze, rs, ms, ext);
			od += ext * d / float(N);
		}
	}
	imageStore(dst, id, vec4(exp(-od), 1.0));
}

#[compute]
#version 450
// Phổ ở thời điểm t, xếp sẵn 8 đại lượng thực vào 4 số phức: (h, Dx) (Dz, hx) (hz, Dxx) (Dzz, Dxz).
#include "song.glslinc"
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba32f, set = 0, binding = 0) uniform restrict readonly image2DArray src;
layout(rgba32f, set = 0, binding = 1) uniform restrict writeonly image2DArray dst_a;
layout(rgba32f, set = 0, binding = 2) uniform restrict writeonly image2DArray dst_b;
layout(push_constant, std430) uniform P { vec4 size; float t; float choppy; float a; float b; } pc;

vec2 cmul(vec2 a, vec2 b) {
	return vec2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x);
}

vec2 im(vec2 a) {
	return vec2(-a.y, a.x);
}

void main() {
	ivec3 id = ivec3(gl_GlobalInvocationID);
	vec2 k = wave_k(id.xy, pc.size[id.z]);
	float kl = max(length(k), 1e-5);
	vec4 h = imageLoad(src, id);
	float w = sqrt(G * kl + 0.000074 * kl * kl * kl) * pc.t;
	vec2 e = vec2(cos(w), sin(w));
	vec2 H = cmul(h.xy, vec2(e.x, -e.y)) + cmul(h.zw, e);
	vec2 iH = im(H);
	float c = pc.choppy;
	vec2 Dx = iH * k.x / kl * c;
	vec2 Dz = iH * k.y / kl * c;
	vec2 hx = iH * k.x;
	vec2 hz = iH * k.y;
	vec2 Dxx = -H * k.x * k.x / kl * c;
	vec2 Dzz = -H * k.y * k.y / kl * c;
	vec2 Dxz = -H * k.x * k.y / kl * c;
	imageStore(dst_a, id, vec4(H + im(Dx), Dz + im(hx)));
	imageStore(dst_b, id, vec4(hz + im(Dxx), Dzz + im(Dxz)));
}

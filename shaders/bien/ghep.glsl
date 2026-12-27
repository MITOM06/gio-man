#[compute]
#version 450
// Từ kết quả FFT ra ảnh dời đỉnh (Dx, h, Dz) và ảnh dốc (hx, hz, bọt, hx^2 + hz^2). Bọt sinh ở chỗ mặt nước gấp lại rồi tan dần.
#include "song.glslinc"
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba32f, set = 0, binding = 0) uniform restrict readonly image2DArray src_a;
layout(rgba32f, set = 0, binding = 1) uniform restrict readonly image2DArray src_b;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2DArray disp;
layout(rgba16f, set = 0, binding = 3) uniform restrict writeonly image2DArray slope;
layout(r32f, set = 0, binding = 4) uniform restrict image2DArray foam;
layout(push_constant, std430) uniform P { vec4 gain; vec4 thr; float dt; float fade; float a; float b; } pc;

void main() {
	ivec3 id = ivec3(gl_GlobalInvocationID);
	float g = pc.gain[id.z];
	vec4 a = imageLoad(src_a, id) * g;
	vec4 b = imageLoad(src_b, id) * g;
	float jx = 1.0 + b.y;
	float jz = 1.0 + b.z;
	float j = jx * jz - b.w * b.w;
	vec2 s = vec2(a.w / max(jx, 0.35), b.x / max(jz, 0.35));
	float f = imageLoad(foam, id).r * exp(-pc.dt * pc.fade);
	f = clamp(max(f, (pc.thr[id.z] - j) * 3.0), 0.0, 1.0);
	imageStore(foam, id, vec4(f));
	imageStore(disp, id, vec4(a.y, a.x, a.z, f));
	imageStore(slope, id, vec4(s, f, dot(s, s)));
}

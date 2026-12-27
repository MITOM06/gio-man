#[compute]
#version 450
// FFT ngược 256 điểm (Stockham cơ số 2) cho một hàng hoặc một cột, làm trọn trong bộ nhớ nhóm nên chỉ hai lượt mỗi ảnh.
#include "song.glslinc"
layout(local_size_x = 128, local_size_y = 1, local_size_z = 1) in;
layout(rgba32f, set = 0, binding = 0) uniform restrict image2DArray img_a;
layout(rgba32f, set = 0, binding = 1) uniform restrict image2DArray img_b;
layout(push_constant, std430) uniform P { int column; int a; int b; int c; } pc;

shared vec4 bufa[2][256];
shared vec4 bufb[2][256];

vec4 rot(vec4 v, vec2 w) {
	return vec4(v.x * w.x - v.y * w.y, v.x * w.y + v.y * w.x, v.z * w.x - v.w * w.y, v.z * w.y + v.w * w.x);
}

ivec3 at(int i) {
	int line = int(gl_WorkGroupID.y);
	return pc.column == 1 ? ivec3(line, i, gl_WorkGroupID.z) : ivec3(i, line, gl_WorkGroupID.z);
}

void main() {
	int j = int(gl_LocalInvocationID.x);
	bufa[0][j] = imageLoad(img_a, at(j));
	bufa[0][j + 128] = imageLoad(img_a, at(j + 128));
	bufb[0][j] = imageLoad(img_b, at(j));
	bufb[0][j + 128] = imageLoad(img_b, at(j + 128));
	int s = 0;
	for (int ns = 1; ns < N; ns *= 2) {
		memoryBarrierShared();
		barrier();
		int k = j % ns;
		float an = PI * float(k) / float(ns);
		vec2 w = vec2(cos(an), sin(an));
		int o = (j / ns) * ns * 2 + k;
		vec4 a0 = bufa[s][j];
		vec4 a1 = rot(bufa[s][j + 128], w);
		vec4 b0 = bufb[s][j];
		vec4 b1 = rot(bufb[s][j + 128], w);
		bufa[1 - s][o] = a0 + a1;
		bufa[1 - s][o + ns] = a0 - a1;
		bufb[1 - s][o] = b0 + b1;
		bufb[1 - s][o + ns] = b0 - b1;
		s = 1 - s;
	}
	memoryBarrierShared();
	barrier();
	imageStore(img_a, at(j), bufa[s][j]);
	imageStore(img_a, at(j + 128), bufa[s][j + 128]);
	imageStore(img_b, at(j), bufb[s][j]);
	imageStore(img_b, at(j + 128), bufb[s][j + 128]);
}

#[compute]
#version 450
// Ảnh trời nhỏ 256 x 256 (vòm trời + mây, không có đĩa mặt trời) cho mặt biển phản chiếu. MODE 0: ghép; MODE 1: thu nhỏ thành mip.
#include "khi_quyen.glslinc"
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform restrict writeonly image2D dst;
layout(set = 0, binding = 1) uniform sampler2D dome_tex;   // MODE 1: mip trước
layout(set = 0, binding = 2) uniform sampler2D cloud_a;
layout(set = 0, binding = 3) uniform sampler2D cloud_b;
layout(push_constant, std430) uniform P { float mode; float blend; float a; float b; } pc;

void main() {
	ivec2 id = ivec2(gl_GlobalInvocationID.xy);
	ivec2 sz = imageSize(dst);
	if (id.x >= sz.x || id.y >= sz.y) {
		return;
	}
	vec2 uv = (vec2(id) + 0.5) / vec2(sz);
	if (pc.mode > 0.5) {
		imageStore(dst, id, textureLod(dome_tex, uv, 0.0));
		return;
	}
	vec3 dir = hemi_dir(uv);
	vec3 c = textureLod(dome_tex, dome_uv(dir), 0.0).rgb;
	vec4 m = mix(textureLod(cloud_a, uv, 0.0), textureLod(cloud_b, uv, 0.0), pc.blend);
	imageStore(dst, id, vec4(c * m.a + m.rgb, m.a));
}

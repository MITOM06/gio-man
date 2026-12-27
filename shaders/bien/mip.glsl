#[compute]
#version 450
// Thu nhỏ một mức mip cho cả ba lớp.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform restrict writeonly image2DArray dst;
layout(set = 0, binding = 1) uniform sampler2DArray src;
layout(push_constant, std430) uniform P { float lod; float a; float b; float c; } pc;

void main() {
	ivec3 id = ivec3(gl_GlobalInvocationID);
	ivec3 sz = imageSize(dst);
	if (id.x >= sz.x || id.y >= sz.y) {
		return;
	}
	imageStore(dst, id, textureLod(src, vec3((vec2(id.xy) + 0.5) / vec2(sz.xy), float(id.z)), pc.lod));
}

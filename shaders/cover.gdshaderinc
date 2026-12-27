// Thảm thực vật quanh máy quay (scripts/grass_field.gd): mọi bụi cỏ, dương xỉ, đá cuội dùng chung vài bộ vị trí mẫu theo ô 16 m;
// độ cao đất và "ở đây mọc gì" đọc từ ba ảnh 192 x 192 (1 điểm = 1 m, cuộn vòng theo toạ độ thế giới) ngay trong vertex shader.

#include "res://shaders/ground_tone.gdshaderinc"

const int FW = 192;
uniform sampler2D f_height : filter_nearest, repeat_enable, hint_default_black;     // độ cao mặt đất (m)
uniform sampler2D f_ground : filter_nearest, repeat_enable, hint_default_black;     // màu đất (sRGB), a = độ dày cỏ
uniform sampler2D f_aux : filter_nearest, repeat_enable, hint_default_black;        // r = tán che, g = cỏ bãi cát, b = sỏi đá
uniform sampler2D noise_a : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 ring = vec4(-2.0, -1.0, 20.0, 28.0);     // hiện dần từ x..y, tắt dần z..w (mét)
uniform float wind = 0.25;
uniform vec4 push[8];                                 // người, ngựa đang giẫm lên: vị trí, bán kính
uniform int push_n = 0;

ivec2 wrap_i(vec2 p) {
	ivec2 i = ivec2(floor(p));
	return ((i % FW) + FW) % FW;
}

// Độ cao nội suy và pháp tuyến đất
float ground_h(vec2 p, out vec3 n) {
	vec2 f = fract(p);
	float a = texelFetch(f_height, wrap_i(p), 0).r;
	float b = texelFetch(f_height, wrap_i(p + vec2(1.0, 0.0)), 0).r;
	float c = texelFetch(f_height, wrap_i(p + vec2(0.0, 1.0)), 0).r;
	float d = texelFetch(f_height, wrap_i(p + vec2(1.0, 1.0)), 0).r;
	n = normalize(vec3(a - b + c - d, 2.0, a - c + b - d));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

vec4 near4(sampler2D t, vec2 p) {
	return texelFetch(t, wrap_i(p + 0.5), 0);
}

// 0..1 theo khoảng cách; r ngẫu nhiên từng bụi nên thưa dần chứ không có đường ranh
float ring_k(float d, float r) {
	float a = mix(ring.x, ring.y, r);
	float b = mix(ring.z, ring.w, r);
	return smoothstep(a - 2.0, a, d) * (1.0 - smoothstep(b - 3.0, b, d));
}

// Độ lệch ngang của ngọn (m trên mỗi mét cao): gió từng cơn chạy qua cánh đồng
vec2 gust(vec2 p, float r) {
	float g = texture(noise_a, p * 0.011 - vec2(0.86, 0.51) * TIME * (0.02 + wind * 0.05)).r;
	g = smoothstep(0.30, 0.75, g);
	float s = wind * (0.25 + 1.15 * g);
	vec2 o = vec2(0.86, 0.51) * s * (0.55 + 0.25 * sin(TIME * 2.3 + p.x * 0.7 + p.y * 0.5 + r * 6.0));
	o += vec2(-0.51, 0.86) * s * 0.16 * sin(TIME * 3.7 + p.x * 1.9 - p.y * 1.3 + r * 9.0);
	return o;
}

// Bị giẫm: trả hướng ngả (xy) và độ rạp (z)
vec3 trodden(vec3 p) {
	vec3 o = vec3(0.0);
	for (int i = 0; i < push_n; i++) {
		vec2 d = p.xz - push[i].xz;
		float r = push[i].w;
		float l = length(d);
		if (l < r && abs(p.y - push[i].y) < 1.3) {
			float k = 1.0 - l / r;
			k = k * (2.0 - k);
			o += vec3(d / max(l, 0.05) * k, k);
		}
	}
	o.z = min(o.z, 1.0);
	return o;
}

// Ánh sáng dưới nước dùng chung cho đáy, san hô, cá, sinh vật, đồ chìm (AM3):
// - vân nắng (tools/sea/tex.py bắn tia thật qua mặt sóng): nước nông nét, càng sâu càng nhoè, to và nhạt, tắt khi trời tối;
// - nước nuốt màu: đỏ mất trước, rồi vàng, lục; tính theo cả quãng nắng đi xuống lẫn quãng tới mắt.
uniform sampler2D caustic : hint_default_black, filter_linear_mipmap, repeat_enable;      // R nét, G nhoè
global uniform vec4 sea_sun;        // xyz = hướng nắng sau khi vào nước (trỏ lên), w = độ mạnh 0..1 (đêm 0,05)
global uniform vec4 sea_push;       // xyz = người đang bơi, w = tầm rẽ (m)

float sea_caustic(vec3 wp, float up, float dist, float dep) {
	if (dep < 0.25 || dist > 90.0) {
		return 0.0;
	}
	// Vân nằm theo tia nắng xiên: vật ở độ sâu khác nhau thì vân lệch nhau.
	vec2 p = wp.xz + sea_sun.xz / max(sea_sun.y, 0.35) * dep;
	float v_deep = smoothstep(2.5, 9.0, dep);
	vec2 d1 = vec2(TIME * 0.021, TIME * 0.013);
	vec2 d2 = vec2(-TIME * 0.017, TIME * 0.019);
	vec2 a = texture(caustic, p * 0.21 + d1).rg;
	vec2 b = texture(caustic, mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * p * 0.17 + d2).rg;
	float v_near = min(a.r, b.r) * 3.0 + a.r * b.r * 1.6 + (a.r + b.r) * 0.35;
	vec2 c = texture(caustic, p * 0.083 + d1 * 0.6).rg;
	vec2 e = texture(caustic, mat2(vec2(0.70, -0.714), vec2(0.714, 0.70)) * p * 0.067 + d2 * 0.6).rg;
	float v_far = min(c.g, e.g) * 2.0 + (c.g + e.g) * 0.30;
	float k = mix(v_near, v_far, v_deep) * exp(-dep * 0.085) * smoothstep(0.25, 1.1, dep) * smoothstep(0.05, 0.75, up);
	return k * sea_sun.w * (1.0 - smoothstep(45.0, 90.0, dist));
}

vec3 sea_filter(float dep, float dist) {
	return exp(-min(max(dep, 0.0), 42.0) * vec3(0.036, 0.0110, 0.0090) - min(dist, 60.0) * vec3(0.030, 0.008, 0.007));
}

vec3 sea_light(vec3 lin, vec3 wp, float up, float dist) {
	float dep = -wp.y;
	if (dep <= 0.0) {
		return lin;
	}
	lin *= 1.0 + sea_caustic(wp, up, dist, dep) * 1.5;
	return lin * sea_filter(dep, dist);
}

// Đung đưa theo sóng dội xuống đáy + rẽ ra khi có người bơi qua. w = trọng số (0 gốc .. 1 ngọn), h = cao trên gốc (m).
vec3 sea_sway(vec3 root, vec3 wp, float w, float h, float amp_m, float speed_k) {
	float ph = dot(root.xz, vec2(0.31, 0.22));
	float s = sin(TIME * 0.85 * speed_k - ph) + 0.35 * sin(TIME * 1.9 * speed_k - ph * 2.3 + h * 1.4);
	float c = cos(TIME * 0.71 * speed_k - ph * 1.3 + h * 0.5);
	vec3 d = vec3(0.86 * s + 0.30, 0.0, 0.50 * s + 0.42 * c) * amp_m * w;
	vec3 off = wp - sea_push.xyz;
	float r = length(off * vec3(1.0, 0.7, 1.0));
	float k = 1.0 - smoothstep(0.25, 1.0, r / sea_push.w);
	d += vec3(off.x, 0.0, off.z) / max(length(off.xz), 0.12) * k * min(w * 1.6, 1.0) * sea_push.w * 0.55;
	d.y -= dot(d.xz, d.xz) * 0.35 / max(h, 0.25);
	return d;
}

// Cây nhỏ ở xa co dần về gốc rồi mất hẳn (thay cho hiện / biến cả ô một lúc). far = 0: không co.
float sea_far(vec3 root, vec3 cam, float far_m) {
	return far_m > 0.0 ? 1.0 - smoothstep(far_m * 0.80, far_m, distance(root, cam)) : 1.0;
}

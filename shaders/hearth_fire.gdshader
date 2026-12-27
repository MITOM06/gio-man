shader_type spatial;
// Lửa củi trong lò: một tấm quay theo máy quay quanh trục đứng, lưỡi lửa là nhiễu cuộn lên, thưa và rách ở ngọn.
// Không cộng dồn ánh sáng (lửa hạt cộng dồn trong nhà tối thành một đốm trắng).
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float seed = 0.0;
uniform float gain = 0.72;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 345.45));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	return vn(p) * 0.55 + vn(p * 2.1 + 7.3) * 0.29 + vn(p * 4.3 + 1.9) * 0.16;
}

void vertex() {
	vec3 r = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(r, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(cross(r, vec3(0.0, 1.0, 0.0)), 0.0), MODEL_MATRIX[3]);
}

void fragment() {
	float y = 1.0 - UV.y;
	float t = TIME * 1.15 + seed * 3.7;
	float sway = fbm(vec2(UV.x * 2.6 + seed, y * 1.7 - t * 1.25)) - 0.5;
	float x = (UV.x - 0.5) * 2.0 + sway * 0.75 * y;
	// Mỗi cột một chiều cao, đổi chậm: vài lưỡi lửa cao thấp khác nhau.
	float tall = (0.22 + 0.95 * fbm(vec2(x * 2.7 + seed * 5.0, t * 0.62))) * (1.0 - pow(min(abs(x), 1.0), 2.6));
	float rag = fbm(vec2(UV.x * 7.5 + seed, y * 3.4 - t * 2.5)) - 0.5;
	float f = 1.0 - y / max(tall, 0.03) + rag * 0.85;
	float a = smoothstep(0.02, 0.42, f) * smoothstep(0.0, 0.07, y) * smoothstep(1.0, 0.86, abs(UV.x - 0.5) * 2.0);
	vec3 c = mix(vec3(0.62, 0.07, 0.008), vec3(1.0, 0.33, 0.035), smoothstep(0.05, 0.40, f));
	c = mix(c, vec3(1.0, 0.66, 0.20), smoothstep(0.38, 0.95, f));
	ALBEDO = c * gain;
	ALPHA = a * mix(0.55, 0.9, smoothstep(0.0, 0.3, y));
}

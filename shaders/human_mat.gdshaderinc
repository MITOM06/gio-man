// Nhịp chớp mắt, liếc mắt, mấp máy miệng: tính thẳng trong shader từ TIME và số riêng của người, CPU không phải làm gì.
float h1(float x) {
	return fract(sin(x * 91.17) * 4375.85);
}

float chop(float t, float s) {
	float c = 2.6 + 2.8 * s;                     // cứ chừng này giây chớp một lần
	float i = floor(t / c + s * 17.0);
	float f = fract(t / c + s * 17.0) * c - h1(i + s) * (c - 0.6);
	return smoothstep(0.0, 0.07, f) * smoothstep(0.24, 0.11, f);
}

vec2 liec(float t, float s) {
	float c = 1.3 + 1.7 * h1(s + 0.3);
	float i = floor(t / c + s * 9.0);
	float f = smoothstep(0.0, 0.05, fract(t / c + s * 9.0));
	vec2 a = vec2(h1(i + s) - 0.5, (h1(i * 1.7 + s) - 0.5) * 0.4);
	vec2 b = vec2(h1(i + 1.0 + s) - 0.5, (h1((i + 1.0) * 1.7 + s) - 0.5) * 0.4);
	return mix(a, b, f) * 0.42;
}

float mieng(float t, float s) {
	float a = t * 7.3 + s * 40.0;
	float n = 0.5 + 0.5 * sin(a + sin(a * 0.43) * 2.0);
	return n * (0.35 + 0.65 * smoothstep(-0.3, 0.4, sin(t * 1.9 + s * 11.0)));
}

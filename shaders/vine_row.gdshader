shader_type spatial;
// Luống nho (O4f 14/12, AH15 26/12 đổi thành giàn nho). Lưới chỉ là tán lá hẹp đứng chia đốt ~0,8 m; shader làm nó giống
// bụi lá leo:
// - đỉnh xô lệch theo nhiễu tính bằng vị trí thế giới (đỉnh chung giữa hai đốt lệch y hệt nhau, không hở);
// - màu lá loang, đọt non sáng trên ngọn, khe tối giữa các chùm lá, mặt gồ ghề (pháp tuyến theo nhiễu);
// - chùm nho tím treo ở nửa dưới tán (UV.y = cao trên đất, mét), xa thì tan vào màu lá;
// - xa thì bỏ chi tiết nhỏ (khỏi nhấp nháy), dưới gốc tối hơn, ánh xuyên lá khi ngược nắng.
render_mode cull_back;

uniform vec3 leaf_dark : source_color = vec3(0.075, 0.16, 0.05);
uniform vec3 leaf_mid : source_color = vec3(0.17, 0.32, 0.08);
uniform vec3 leaf_new : source_color = vec3(0.45, 0.60, 0.17);
uniform vec3 grape_a : source_color = vec3(0.24, 0.08, 0.26);
uniform vec3 grape_b : source_color = vec3(0.42, 0.20, 0.44);
uniform float jitter = 0.22;

varying vec3 wp;
varying float hgt;

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x),
			mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x),
			mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 d = vec3(vnoise(w * 1.7), vnoise(w * 1.7 + 11.3), vnoise(w * 1.7 + 23.7)) - 0.5;
	d.y = abs(d.y) * 0.8;          // ngọn chỉ phồng lên, không lõm xuống
	VERTEX += d * jitter;          // lưới gộp chỉ dời gốc, không xoay / co giãn
	wp = w + d * jitter;
	hgt = UV.y;
}

void fragment() {
	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float dist = length(wp - CAMERA_POSITION_WORLD);
	float near = 1.0 - smoothstep(25.0, 90.0, dist);
	float n1 = vnoise(wp * 5.0);
	float n2 = vnoise(wp * 17.0);
	float n3 = vnoise(wp * 1.1);
	float top = smoothstep(0.3, 0.95, wn.y);
	vec3 col = mix(leaf_dark, leaf_mid, n1 * 0.8 + n3 * 0.3);
	col = mix(col, leaf_new, top * smoothstep(0.5, 0.85, n2 * 0.55 + n3 * 0.55) * mix(0.5, 1.0, near));
	float gaps = smoothstep(0.28, 0.06, n2) * near;
	col *= 1.0 - 0.6 * gaps;
	// Chùm nho: ô 0,34 m theo vị trí thế giới, mỗi ô có thể có một chùm thuôn xuống, trong chùm là từng quả tròn.
	float side = 1.0 - top;
	vec3 cp = wp / vec3(0.34, 0.42, 0.34);
	vec3 cell = floor(cp);
	vec3 q = fract(cp) - 0.5;
	float has = step(0.52, hash3(cell + 3.7));
	float body = 1.0 - smoothstep(0.24, 0.32, length(q.xz) + max(-q.y, 0.0) * 0.45 + max(q.y - 0.25, 0.0) * 2.0);
	float bunch = has * body * smoothstep(1.02, 0.88, hgt) * smoothstep(0.3, 0.6, side) * (1.0 - smoothstep(30.0, 70.0, dist));
	vec3 bp = fract(wp / 0.045) - 0.5;
	float berry = 1.0 - smoothstep(0.15, 0.62, length(bp));
	col = mix(col, mix(grape_a * 0.5, mix(grape_a, grape_b, berry), 0.35 + 0.65 * berry), bunch);
	ALBEDO = col;
	// Mặt gồ ghề: nghiêng pháp tuyến theo đạo hàm nhiễu (sai phân).
	float e = 0.03;
	vec3 g = vec3(vnoise((wp + vec3(e, 0, 0)) * 17.0) - n2, vnoise((wp + vec3(0, e, 0)) * 17.0) - n2,
		vnoise((wp + vec3(0, 0, e)) * 17.0) - n2) / e;
	vec3 g1 = vec3(vnoise((wp + vec3(e, 0, 0)) * 5.0) - n1, vnoise((wp + vec3(0, e, 0)) * 5.0) - n1,
		vnoise((wp + vec3(0, 0, e)) * 5.0) - n1) / e;
	vec3 nw = normalize(wn - (g * 0.022 * near + g1 * 0.05));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ROUGHNESS = mix(0.72, 0.38, bunch);
	SPECULAR = 0.3;
	AO = mix(0.45, 1.0, smoothstep(-0.4, 0.7, wn.y)) * (1.0 - 0.35 * gaps);
	AO_LIGHT_AFFECT = 0.35;
	BACKLIGHT = leaf_mid * 0.7;
}

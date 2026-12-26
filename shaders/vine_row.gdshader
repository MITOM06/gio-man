shader_type spatial;
// Luống nho (O4f 14/12, AH15 26/12 đổi thành giàn nho). Lưới chỉ là tán lá hẹp đứng chia đốt ~0,8 m; shader làm nó giống
// bụi lá leo:
// - đỉnh xô lệch theo nhiễu tính bằng vị trí thế giới (đỉnh chung giữa hai đốt lệch y hệt nhau, không hở);
// - màu lá loang, đọt non sáng trên ngọn, khe tối giữa các chùm lá, mặt gồ ghề (pháp tuyến theo nhiễu);
// - đứng gần thì có thêm cụm lá thật và chùm nho phủ ngoài (vine_leaf.gdshader), ống này chỉ còn là lõi;
// - xa thì bỏ chi tiết nhỏ (khỏi nhấp nháy), dưới gốc tối hơn, ánh xuyên lá khi ngược nắng.
render_mode cull_back;

uniform vec3 leaf_dark : source_color = vec3(0.075, 0.16, 0.05);
uniform vec3 leaf_mid : source_color = vec3(0.17, 0.32, 0.08);
uniform vec3 leaf_new : source_color = vec3(0.45, 0.60, 0.17);
uniform float jitter = 0.2;

varying vec3 wp;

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
	// Đứng gần đã có cụm lá thật phủ ngoài: ống lùi về làm bóng tối trong tán; xa thì ngọn sáng lên cho cùng màu với lá.
	col *= mix(mix(0.9, 1.7, top), 0.5, 1.0 - smoothstep(18.0, 38.0, dist));
	ALBEDO = col;
	// Mặt gồ ghề: nghiêng pháp tuyến theo đạo hàm nhiễu (sai phân).
	float e = 0.03;
	vec3 g = vec3(vnoise((wp + vec3(e, 0, 0)) * 17.0) - n2, vnoise((wp + vec3(0, e, 0)) * 17.0) - n2,
		vnoise((wp + vec3(0, 0, e)) * 17.0) - n2) / e;
	vec3 g1 = vec3(vnoise((wp + vec3(e, 0, 0)) * 5.0) - n1, vnoise((wp + vec3(0, e, 0)) * 5.0) - n1,
		vnoise((wp + vec3(0, 0, e)) * 5.0) - n1) / e;
	vec3 nw = normalize(wn - (g * 0.022 * near + g1 * 0.05));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ROUGHNESS = 0.72;
	SPECULAR = 0.3;
	AO = mix(0.45, 1.0, smoothstep(-0.4, 0.7, wn.y)) * (1.0 - 0.35 * gaps);
	AO_LIGHT_AFFECT = 0.35;
	BACKLIGHT = leaf_mid * 0.7;
}

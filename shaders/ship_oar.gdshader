shader_type spatial;
render_mode cull_disabled;
// Mái chèo dài của xebec (ShipSpecial._oars). Mỗi đỉnh nằm trong khung của mái chèo: VERTEX.x = đi ra ngoài mạn (m),
// y, z = bề dày; UV = (z, y) và UV2.x = x của lỗ chèo (có dấu mạn). row = 1 chèo ra hết, 0 kéo vào trong lỗ. phase = nhịp.
instance uniform float row = 0.0;
instance uniform float phase = 0.0;
uniform sampler2D wood : source_color, repeat_enable, filter_linear_mipmap;
uniform float len = 8.6;

vec3 swing(vec3 v, float a, float b) {
	v = vec3(v.x * cos(b) - v.y * sin(b), v.x * sin(b) + v.y * cos(b), v.z);
	return vec3(v.x * cos(a) - v.z * sin(a), v.y, v.x * sin(a) + v.z * cos(a));
}

varying float along;
varying float seed;

void vertex() {
	float side = sign(UV2.x);
	seed = fract(UV.x * 1.37 + side * 0.31);
	float ph = phase + seed * 0.30;
	along = VERTEX.x;
	float d = max(VERTEX.x - len * (1.0 - row), 0.0);
	float thick = step(0.001, d) * min(row * 8.0, 1.0);
	// Đẩy nước: mái quét từ mũi về đuôi, chìm dưới mặt nước nửa nhịp; nửa nhịp kia nhấc lên đưa về trước.
	float a = -cos(ph) * 0.42 * row;
	float b = -asin(clamp((UV.y + 0.25) / (len * 0.97), 0.0, 0.9)) + (0.5 - 0.5 * smoothstep(-0.35, 0.35, sin(ph))) * 0.15;
	float turn = smoothstep(-0.3, 0.3, sin(ph)) * 1.2;      // xoay mái: dựng đứng khi ở dưới nước
	vec3 q = vec3(0.0, VERTEX.y * cos(turn) - VERTEX.z * sin(turn), VERTEX.y * sin(turn) + VERTEX.z * cos(turn)) * thick;
	vec3 nq = vec3(NORMAL.x, NORMAL.y * cos(turn) - NORMAL.z * sin(turn), NORMAL.y * sin(turn) + NORMAL.z * cos(turn));
	vec3 p = swing(vec3(d, q.y, q.z), a, b);
	vec3 n = swing(nq, a, b);
	VERTEX = vec3(UV2.x + side * p.x, UV.y + p.y, UV.x + p.z);
	NORMAL = normalize(vec3(side * n.x, n.y, n.z));
}

void fragment() {
	if (row < 0.01) {
		discard;
	}
	vec3 t = texture(wood, vec2(along * 0.35 + seed, UV2.y * 0.3 + seed * 3.0)).rgb * 1.7;
	float wet = smoothstep(len - 2.6, len - 1.2, along);
	ALBEDO = vec3(0.30, 0.205, 0.125) * t * mix(1.0, 0.55, wet);
	ROUGHNESS = mix(0.82, 0.35, wet);
}

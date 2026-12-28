shader_type canvas_item;
// AQ5: mây che hải đồ. Lưới đã đi (Game.fog, 1 điểm ảnh = 150 m) làm mượt bằng B-spline rồi xé mép theo vân mây;
// mây trắng có khối nhờ so vân ở hai điểm lệch theo hướng sáng, thêm nét mực mảnh cho hợp giấy vẽ.
uniform sampler2D mask_a : filter_linear, repeat_disable;     // lưới lần mở trước
uniform sampler2D mask_b : filter_linear, repeat_disable;     // lưới bây giờ
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec2 corner;            // góc tây bắc của lưới (m)
uniform vec2 span;              // bề rộng lưới (m)
uniform vec2 origin;            // toạ độ thế giới ở góc trên trái ô vẽ (m)
uniform vec2 area;              // cỡ ô vẽ (điểm ảnh)
uniform float mpp = 10.0;       // mét mỗi điểm ảnh
uniform float turn = 1.0;       // 0 = theo mask_a, 1 = theo mask_b
uniform float puff = 620.0;     // một đám vân rộng chừng này điểm ảnh
uniform float ink = 1.0;        // độ đậm nét mực
uniform float drop = 6.0;       // bóng mây đổ xuống giấy lệch chừng này điểm ảnh
uniform vec4 light : source_color = vec4(0.985, 0.972, 0.940, 1.0);
uniform vec4 shade : source_color = vec4(0.700, 0.735, 0.745, 1.0);
uniform vec4 line_ink : source_color = vec4(0.27, 0.24, 0.22, 1.0);

float grid(sampler2D t, vec2 uv) {
	vec2 sz = vec2(textureSize(t, 0));
	vec2 p = uv * sz - 0.5;
	vec2 f = fract(p);
	p -= f;
	vec2 f2 = f * f;
	vec2 f3 = f2 * f;
	vec2 w0 = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0;
	vec2 w1 = (4.0 - 6.0 * f2 + 3.0 * f3) / 6.0;
	vec2 w2 = (1.0 + 3.0 * f + 3.0 * f2 - 3.0 * f3) / 6.0;
	vec2 w3 = f3 / 6.0;
	vec2 g0 = w0 + w1;
	vec2 g1 = w2 + w3;
	vec2 h0 = (p - 0.5 + w1 / g0) / sz;
	vec2 h1 = (p + 1.5 + w3 / g1) / sz;
	return g0.y * (g0.x * textureLod(t, vec2(h0.x, h0.y), 0.0).r + g1.x * textureLod(t, vec2(h1.x, h0.y), 0.0).r)
		+ g1.y * (g0.x * textureLod(t, vec2(h0.x, h1.y), 0.0).r + g1.x * textureLod(t, vec2(h1.x, h1.y), 0.0).r);
}

float layer(vec2 p) {
	return texture(noise, p).r * 0.62 + texture(noise, p * 2.13 + vec2(0.31, 0.67)).r * 0.26 + texture(noise, p * 4.7 + vec2(0.73, 0.19)).r * 0.12;
}

// Vân mây giữ cỡ trên màn hình dù phóng tới đâu: trộn hai cỡ liền nhau theo mức phóng.
float puffs(vec2 w) {
	float l = log2(mpp);
	float s = puff * exp2(floor(l));
	vec2 d = vec2(TIME * 0.0016, TIME * 0.0007);
	return mix(layer(w / s + d), layer(w / (s * 2.0) + d), smoothstep(0.0, 1.0, fract(l)));
}

float open_at(vec2 w, float n) {
	vec2 uv = (w - corner) / span;
	float b = grid(mask_b, uv);
	if (turn < 1.0) {
		float k = clamp(turn * 1.7 - n * 0.7, 0.0, 1.0);
		b = mix(grid(mask_a, uv), b, k);
	}
	return b;
}

float cover(vec2 w, float n) {
	float m = open_at(w, n);
	float rag = 4.0 * m * (1.0 - m);
	return smoothstep(0.34, 0.60, 1.0 - m + (n - 0.5) * 1.5 * rag);
}

void fragment() {
	vec2 w = origin + UV * area * mpp;
	float n = puffs(w);
	float c = cover(w, n);
	float under = cover(w - vec2(drop, drop * 1.4) * mpp, n);
	if (c + under < 0.004) {
		discard;
	}
	vec2 toward = vec2(-7.0, -9.0) * mpp;
	float n2 = puffs(w + toward);
	float lit = clamp(0.60 + (n - n2) * 5.5 + (n - 0.5) * 0.9, 0.0, 1.0);
	vec3 col = mix(shade.rgb, light.rgb, lit);
	// Nét mực: đường đồng mức của vân mây, đứt quãng theo một vân khác.
	float lv = n * 6.0;
	float line = 1.0 - smoothstep(0.5, 1.5, abs(fract(lv) - 0.5) / max(fwidth(lv), 0.0001));
	float broken = smoothstep(0.50, 0.66, texture(noise, w / (puff * 0.8 * mpp) + 0.4).r);
	col = mix(col, line_ink.rgb, line * broken * 0.20 * ink);
	// Mép mây có viền mực mảnh.
	float rim = smoothstep(0.25, 0.55, c) * (1.0 - smoothstep(0.55, 0.95, c));
	col = mix(col, line_ink.rgb, rim * 0.34 * ink);
	float sh = under * 0.30 * (1.0 - c);
	float a = c + sh;
	COLOR = vec4((col * c + vec3(0.13, 0.10, 0.07) * sh) / max(a, 0.001), a);
}

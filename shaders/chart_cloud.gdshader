shader_type canvas_item;
// AQ5: mây che hải đồ. Mỗi ô lưới có một cụm mây tròn vẽ chồng từ trên xuống dưới như tranh khắc; cụm nào nằm ở chỗ đã
// đi tới (Game.fog, 1 điểm ảnh = 150 m) thì co lại rồi mất, nên mép mây tự thành hình vòng cung chứ không phải đường cắt.
uniform sampler2D mask_a : filter_linear, repeat_disable;     // lưới lần mở trước
uniform sampler2D mask_b : filter_linear, repeat_disable;     // lưới bây giờ
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec2 corner;            // góc tây bắc của lưới (m)
uniform vec2 span;              // bề rộng lưới (m)
uniform vec2 origin;            // toạ độ thế giới ở góc trên trái ô vẽ (m)
uniform vec2 area;              // cỡ ô vẽ (điểm ảnh)
uniform float mpp = 10.0;       // mét mỗi điểm ảnh
uniform float turn = 1.0;       // 0 = theo mask_a, 1 = theo mask_b
uniform float puff = 56.0;         // cụm mây rộng chừng này điểm ảnh (tới gấp đôi, tuỳ mức phóng)
uniform float ink = 1.0;        // độ đậm nét mực
uniform float drop = 14.0;       // bóng mây đổ xuống giấy lệch chừng này điểm ảnh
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

vec3 rnd(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yxz + 33.33);
	return fract((q.xxy + q.yzz) * q.zyx);
}

// Chỗ w đã hết mây chưa (0..1); h lệch giờ tan của từng cụm.
float open_at(vec2 w, float h) {
	vec2 uv = (w - corner) / span;
	float b = textureLod(mask_b, uv, 0.0).r;
	return turn < 1.0 ? mix(textureLod(mask_a, uv, 0.0).r, b, clamp(turn * 1.8 - h * 0.8, 0.0, 1.0)) : b;
}

// Chỗ quang nhất quanh tâm cụm: cụm nào thò vào vùng đã đi tới thì co lại, khỏi che mất bờ.
float near_open(vec2 w, float r, float h) {
	return max(max(open_at(w + vec2(r, r), h), open_at(w - vec2(r, r), h)), max(open_at(w + vec2(r, -r), h), open_at(w + vec2(-r, r), h)));
}

// Một lượt cụm mây cỡ cell mét chồng lên nền có sẵn. few: chỉ giữ chừng này phần số cụm.
vec4 heap(vec4 under, vec2 w, float cell, float few, float soft) {
	vec2 slip = vec2(TIME * 0.006, TIME * 0.0024);
	float n = texture(noise, w / (cell * 5.0)).r;
	float fine = texture(noise, w / (cell * 1.7) + 0.3).r;
	vec2 p = w / cell + slip + (vec2(n, texture(noise, w / (cell * 5.0) + 0.5).r) - 0.5) * 0.34;
	vec2 id = floor(p);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = id + vec2(float(i), float(j));
			vec3 h = rnd(c + few * 17.0);
			if (h.z > few) {
				continue;
			}
			vec2 at = c + 0.5 + (h.xy - 0.5) * 0.5;
			if (distance(p, at) > 1.16) {
				continue;
			}
			float r = mix(0.66, 1.05, fract(h.z * 7.3 + h.x)) * (1.0 - smoothstep(0.20, 0.80, near_open((at - slip) * cell, cell * 0.30, h.x)));
			if (r < 0.26) {
				continue;
			}
			vec2 v = (p - at) / r;
			float d = length(v) + (fine - 0.5) * 0.16;
			float a = 1.0 - smoothstep(soft, 1.0, d);
			if (a <= 0.0) {
				continue;
			}
			float lit = clamp(0.80 - v.y * 0.42 - v.x * 0.20 - d * d * 0.16 + (fine - 0.5) * 0.34 + (n - 0.5) * 0.36, 0.0, 1.0);
			vec3 col = mix(shade.rgb, light.rgb, lit);
			float rim = smoothstep(soft - 0.10, soft + 0.06, d);
			col = mix(col, line_ink.rgb, rim * 0.12 * ink * step(v.y + v.x * 0.5, 0.35));
			under = vec4(mix(under.rgb, col, a), a + under.a * (1.0 - a));
		}
	}
	return under;
}

vec4 clouds(vec2 w, float cell) {
	// Nền dưới các cụm mây lùi vào trong, để mép mây là vòng cung của chính các cụm.
	float back = cell * 0.55;
	float m = max(max(open_at(w + vec2(back, 0.0), 0.0), open_at(w - vec2(back, 0.0), 0.0)), max(open_at(w + vec2(0.0, back), 0.0), open_at(w - vec2(0.0, back), 0.0)));
	vec4 c = vec4(mix(shade.rgb, light.rgb, 0.45), 1.0 - smoothstep(0.05, 0.6, m));
	c = heap(c, w + cell * 0.5, cell * 1.3, 0.999, 0.74);
	c = heap(c, w, cell, 1.0, 0.80);
	return heap(c, w + cell * 0.37, cell * 0.55, 0.30, 0.66);
}

void fragment() {
	vec2 w = origin + UV * area * mpp;
	float l = log2(mpp);
	float cell = puff * exp2(floor(l) + 1.0);
	vec4 c = clouds(w, cell);
	float to_next = smoothstep(0.75, 1.0, fract(l));
	if (to_next > 0.0) {
		vec4 c2 = clouds(w, cell * 2.0);
		c = mix(vec4(c.rgb * c.a, c.a), vec4(c2.rgb * c2.a, c2.a), to_next);
		c.rgb /= max(c.a, 0.001);
	}
	float sh = (1.0 - smoothstep(0.05, 0.70, grid(mask_b, (w - vec2(drop, drop * 1.4) * mpp - corner) / span))) * 0.20 * (1.0 - c.a) * turn;
	float a = c.a + sh;
	if (a < 0.004) {
		discard;
	}
	// Khoảng sáng khoảng râm rộng trên mặt mây, khỏi đều tăm tắp.
	float vast = texture(noise, w / (puff * 26.0 * mpp)).r - 0.5;
	c.rgb = mix(c.rgb, shade.rgb, clamp(vast * 1.6, 0.0, 0.55));
	COLOR = vec4((c.rgb * c.a + vec3(0.13, 0.10, 0.07) * sh) / a, a);
}

// Lớp sinh vật bám trên đá, tường, gỗ chìm lâu năm (assets/sea/phu_*, tools/sea/tex.py): tảo, tảo san hô hồng, hà, đốm bọt biển; mặt ngửa đọng bùn cát.
uniform sampler2D phu_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;      // màu + độ cao
uniform sampler2D phu_n : filter_linear_mipmap_anisotropic, repeat_enable;                    // pháp tuyến xy + nhám
uniform sampler2D noise_a : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float growth = 1.0;           // 0 = sạch, 1 = phủ kín chừa vài mảng
uniform float silt = 0.6;             // bùn cát đọng mặt ngửa
uniform vec3 silt_col = vec3(0.235, 0.205, 0.150);

// c, hgt: màu và độ cao nền; an: trọng số ba mặt; p: vị trí để chiếu; wn: pháp tuyến không gian của p; g: độ lệch pháp tuyến cộng dồn.
void grow(inout vec3 c, inout vec3 g, float hgt, vec3 an, vec3 p, float up, float ao, float dep) {
	float s = 0.42;
	vec4 a = vec4(0.0);
	vec3 q = vec3(0.0);
	if (an.x > 0.10) { a += texture(phu_c, p.zy * s) * an.x; vec2 n = texture(phu_n, p.zy * s).xy - 0.5; q += vec3(0.0, n.y, n.x) * an.x; }
	if (an.y > 0.10) { a += texture(phu_c, p.xz * s) * an.y; vec2 n = texture(phu_n, p.xz * s).xy - 0.5; q += vec3(n.x, 0.0, -n.y) * an.y; }
	if (an.z > 0.10) { a += texture(phu_c, p.xy * s) * an.z; vec2 n = texture(phu_n, p.xy * s).xy - 0.5; q += vec3(n.x, n.y, 0.0) * an.z; }
	a /= max(dot(step(0.10, an), an), 0.2);
	float big = texture(noise_a, p.xz * 0.045 + p.y * 0.031).r;
	float mid = texture(noise_a, p.xz * 0.21 + p.y * 0.17).r;
	// Mặt sáng nhiều tảo, gầm tối nhiều bọt biển và tảo hồng; xuống sâu quá 35 m thì chỉ còn lác đác.
	float want = growth * mix(1.15, 0.35, smoothstep(26.0, 46.0, dep)) * smoothstep(0.1, 1.2, dep);
	float m = smoothstep(0.28, 0.62, want * (0.55 + 0.45 * big + 0.35 * (mid - 0.5)) + (a.a - hgt) * 0.45 - 0.06);
	vec3 gc = a.rgb * 1.35;
	float dark = 1.0 - smoothstep(-0.2, 0.35, up);
	float l = dot(gc, vec3(0.33));
	gc = mix(gc, vec3(l) * vec3(1.55, 0.82, 0.80), dark * 0.45);
	c = mix(c, gc, m * 0.92);
	g = mix(g, q * 2.2, m * 0.85);
	float si = silt * smoothstep(0.62, 0.92, up + (mid - 0.5) * 0.35 - (a.a - 0.5) * 0.25) * smoothstep(0.35, 0.8, ao);
	c = mix(c, silt_col * (0.75 + 0.5 * mid), si * 0.85);
	g *= 1.0 - si * 0.6;
}

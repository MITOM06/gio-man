shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// Thân tàu: ván ghép chạy theo đường cong boong (mạch xảm hắc ín, mối nối so le, đinh gỗ), sơn đã phai
// và tróc lộ gỗ, mép nước ướt sẫm, rêu bám. Toạ độ y của mesh: 0 là mớn nước.
// UV2 = (dọc thân theo m, cao độ đã trừ độ cong boong) để ván không cắt ngang đường cong mạn.

uniform sampler2D detail : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D detail_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float plank_w = 0.30;

varying vec3 lpos;

void vertex() {
	lpos = VERTEX;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec3 d = texture(detail, UV).rgb;
	float n = texture(noise, vec2(lpos.z * 0.09, lpos.y * 0.21)).r;
	float n2 = texture(noise, vec2(lpos.z * 0.41, lpos.y * 0.55)).r;
	float wet = 1.0 - smoothstep(0.35, 1.35, lpos.y + (n - 0.5) * 1.1);
	float moss = (1.0 - smoothstep(0.10, 0.80, lpos.y + (n2 - 0.5) * 0.9)) * smoothstep(0.25, 0.55, n);
	// Vệt nước chảy và muối đọng dọc mạn.
	float streak = smoothstep(0.55, 0.85, texture(noise, vec2(lpos.z * 0.9, lpos.y * 0.035)).r) * (1.0 - smoothstep(0.5, 3.5, lpos.y));

	// Ván: mỗi dải cao plank_w, dài ~5,5 m, mối nối so le giữa các dải.
	float v = UV2.y / plank_w;
	float row = floor(v);
	float u = UV2.x / 5.5 + hash(vec2(row, 3.0));
	float board = hash(vec2(row, floor(u)));
	float fv = fract(v);
	float aa = max(fwidth(v), 1e-4);
	float aau = max(fwidth(u), 1e-5);
	// Mạch xảm: nhìn xa thì mờ dần để khỏi nhấp nháy.
	float far_k = 1.0 - smoothstep(0.25, 0.8, aa);
	float seam = max(1.0 - smoothstep(0.045, 0.045 + aa, min(fv, 1.0 - fv)),
		1.0 - smoothstep(0.003, 0.003 + aau, min(fract(u), 1.0 - fract(u)))) * far_k;
	// Mép trên mỗi tấm hứng sáng, mép dưới tối: ván nhìn ra khối.
	float lip = (smoothstep(0.72, 0.95, fv) - (1.0 - smoothstep(0.06, 0.32, fv))) * far_k;
	// Hai đinh gỗ ở mỗi đầu tấm.
	vec2 nail = vec2((min(fract(u), 1.0 - fract(u)) * 5.5 - 0.18) / 0.028, (abs(fv - 0.5) - 0.22) * plank_w / 0.028);
	float peg = (1.0 - smoothstep(0.7, 1.2, length(nail))) * far_k;

	vec3 c = COLOR.rgb;
	// Sơn dầu lâu ngày: bớt chói, xỉn đi, mỗi tấm một sắc.
	c = mix(c, vec3(dot(c, vec3(0.30, 0.59, 0.11))), 0.16) * (0.93 + (board - 0.5) * 0.20 + (n - 0.5) * 0.16);
	// Tróc sơn lộ gỗ, nhiều nhất quanh mạch và gần nước.
	float chip = smoothstep(0.70, 0.86, texture(noise, vec2(UV2.x * 0.55 + board, UV2.y * 1.9)).r + seam * 0.08 + (1.0 - smoothstep(0.3, 2.5, lpos.y)) * 0.07);
	c = mix(c, vec3(0.34, 0.25, 0.17), chip * 0.42) + vec3(0.022, 0.017, 0.012);
	c *= d / 0.82;
	c *= 1.0 - wet * 0.32;
	c = mix(c, c * 1.22 + vec3(0.025), streak * 0.35 * (1.0 - wet));
	c = mix(c, vec3(0.13, 0.19, 0.09) * (0.6 + d.g), moss * 0.8);
	c *= 1.0 + lip * 0.14;
	c *= 1.0 - max(seam * 0.52, peg * 0.36);
	ALBEDO = pow(max(c, vec3(0.0)), vec3(2.2));
	ROUGHNESS = mix(mix(0.78, 0.95, max(chip, seam)), 0.28, wet * (1.0 - moss));
	SPECULAR = 0.35;
	NORMAL_MAP = texture(detail_n, UV).rgb;
	NORMAL_MAP_DEPTH = 1.1;
}

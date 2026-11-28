shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Đổi đạo cụ Kenney (dùng bảng màu "colormap") sang chất liệu thật.
// Mỗi điểm ảnh của colormap được so với bảng màu gốc của Kenney để biết là gỗ, sắt, vải, đồng...,
// phần sáng tối có sẵn trong ô màu (đổ bóng giả) được giữ lại, rồi phủ vân gỗ / vân vải / gỉ sắt / vân đá.

uniform sampler2D atlas : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D noise_a : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float stone_mode = 0.0;      // 1 = màu xám-xanh là đá (tháp, tường, đá lửa trại), không phải sắt
uniform float scale = 1.0;           // tỉ lệ vân theo kích thước model
uniform vec3 tint : source_color = vec3(1.0);

varying vec3 opos;
varying vec3 onrm;

// Bảng màu Kenney (sRGB) và lớp chất liệu tương ứng.
// 0 gỗ vừa, 1 gỗ sẫm, 2 gỗ sáng / dây thừng, 3 vải bạt, 4 đồng thau, 5 vải đỏ, 6 sắt, 7 sắt sẫm,
// 8 vải trắng, 9 xanh lá, 10 tím, 11 đen
const int N = 16;
const vec3 PAL[16] = vec3[16](
	vec3(1.000, 0.494, 0.267), vec3(0.690, 0.376, 0.255), vec3(0.945, 0.592, 0.424), vec3(0.949, 0.749, 0.600),
	vec3(0.992, 0.894, 0.780), vec3(1.000, 0.753, 0.267), vec3(0.812, 0.325, 0.310), vec3(0.404, 0.580, 0.851),
	vec3(0.627, 0.659, 0.788), vec3(0.525, 0.545, 0.631), vec3(0.220, 0.220, 0.239), vec3(0.816, 0.910, 1.000),
	vec3(1.000, 1.000, 1.000), vec3(0.380, 0.796, 0.545), vec3(0.659, 0.471, 0.910), vec3(0.000, 0.000, 0.000));
const int CLS[16] = int[16](0, 1, 2, 2, 3, 4, 5, 6, 6, 7, 7, 8, 8, 9, 10, 11);

float lum(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

vec3 desat(vec3 c, float k) {
	return mix(vec3(lum(c)), c, k);
}

void vertex() {
	opos = VERTEX;
	onrm = NORMAL;
}

void fragment() {
	vec3 src = texture(atlas, UV).rgb;
	vec3 s_srgb = pow(src, vec3(1.0 / 2.2));
	// Ô màu gần nhất trong bảng (so trên sắc độ đã chuẩn hoá độ sáng để nhận đúng cả phần tối của ô).
	int best = 0;
	float bd = 1e9;
	for (int i = 0; i < N; i++) {
		vec3 p = PAL[i];
		float lp = max(lum(p), 0.001);
		float ls = max(lum(s_srgb), 0.001);
		vec3 a = (i == 15 || i == 10) ? s_srgb : s_srgb / ls;
		vec3 b = (i == 15 || i == 10) ? p : p / lp;
		float d = distance(a, b) + abs(ls - lp) * 0.35;
		if (d < bd) {
			bd = d;
			best = i;
		}
	}
	float shade = clamp(lum(s_srgb) / max(lum(PAL[best]), 0.02), 0.45, 1.3);
	if (best == 15) {
		shade = 1.0;
	}
	int cls = CLS[best];

	// Toạ độ vân: chiếu theo mặt có pháp tuyến lớn nhất (vân chạy dọc trục Y trên mặt đứng).
	vec3 an = abs(normalize(onrm));
	vec3 p = opos * scale;
	vec2 uv_side = an.x > an.z ? vec2(p.z, p.y) : vec2(p.x, p.y);
	vec2 uv = an.y > 0.6 ? vec2(p.x, p.z) : uv_side;
	float n1 = texture(noise_a, uv * vec2(0.35, 0.35)).r;
	float n2 = texture(noise_a, uv * vec2(1.7, 1.7) + 0.37).r;

	vec3 col;
	float rough = 0.85;
	float metal = 0.0;
	float nm_depth = 0.6;
	vec2 nuv = uv;

	if (cls <= 2) {
		// Gỗ: vân dài theo một trục, có thớ đậm nhạt.
		vec3 dark = vec3(0.28, 0.18, 0.11);
		vec3 light = cls == 0 ? vec3(0.56, 0.40, 0.26) : (cls == 1 ? vec3(0.42, 0.29, 0.19) : vec3(0.66, 0.52, 0.36));
		vec2 guv = an.y > 0.6 ? vec2(p.x * 0.4, p.z * 7.0) : vec2(uv_side.x * 7.0, uv_side.y * 0.35);
		float g = texture(noise_a, guv).r;
		float rings = 0.5 + 0.5 * sin((g * 6.0 + uv_side.x * 2.0) * 6.2831);
		col = mix(light * 0.72, light * 1.05, rings * 0.55 + n1 * 0.45);
		col = mix(col, dark, smoothstep(0.62, 0.92, g) * 0.45);
		rough = 0.82;
		nuv = guv * 0.5;
		nm_depth = 0.9;
	} else if (cls == 3 || cls == 8) {
		// Vải bạt / vải trắng: sợi đan.
		vec3 base = cls == 3 ? vec3(0.80, 0.73, 0.60) : vec3(0.86, 0.84, 0.78);
		float weave = 0.92 + 0.08 * sin(uv.x * 220.0) * sin(uv.y * 220.0);
		col = base * weave * mix(0.86, 1.04, n1);
		col = mix(col, col * vec3(0.85, 0.80, 0.70), smoothstep(0.6, 0.9, n2) * 0.5);
		rough = 0.95;
		nm_depth = 0.25;
		nuv = uv * 3.0;
	} else if (cls == 4) {
		// Đồng thau / vàng.
		col = vec3(0.78, 0.62, 0.32) * mix(0.8, 1.1, n2);
		metal = 0.85;
		rough = 0.35;
		nm_depth = 0.2;
	} else if (cls == 5) {
		col = vec3(0.55, 0.17, 0.14) * mix(0.85, 1.05, n1);
		rough = 0.9;
		nm_depth = 0.3;
	} else if (cls == 6 || cls == 7) {
		if (stone_mode > 0.5) {
			// Đá: xám ấm, loang, có vân.
			vec3 base = cls == 6 ? vec3(0.66, 0.64, 0.60) : vec3(0.52, 0.51, 0.49);
			col = base * mix(0.75, 1.1, n1) * mix(0.9, 1.05, n2);
			rough = 0.95;
			nm_depth = 1.2;
			nuv = uv * 0.8;
		} else {
			// Sắt rèn: xám đen, gỉ loang.
			vec3 base = cls == 6 ? vec3(0.36, 0.35, 0.34) : vec3(0.26, 0.25, 0.25);
			float rust = smoothstep(0.62, 0.80, n1 * 0.7 + n2 * 0.3);
			col = mix(base * mix(0.85, 1.15, n2), vec3(0.42, 0.24, 0.13), rust * 0.7);
			metal = mix(0.45, 0.05, rust);
			rough = mix(0.5, 0.9, rust);
			nm_depth = 0.5;
		}
	} else if (cls == 9) {
		col = vec3(0.30, 0.45, 0.28) * mix(0.8, 1.1, n1);
		rough = 0.55;
		nm_depth = 0.3;
	} else if (cls == 10) {
		col = desat(vec3(0.33, 0.22, 0.42), 0.5);
		rough = 0.9;
	} else {
		col = vec3(0.12, 0.12, 0.13) * mix(0.9, 1.2, n1);
		rough = 0.9;
	}

	// Các màu ở trên viết theo sRGB cho dễ chọn; đổi sang tuyến tính trước khi chiếu sáng.
	ALBEDO = pow(max(col * shade, vec3(0.0)), vec3(2.2)) * tint;
	ROUGHNESS = rough;
	METALLIC = metal;
	NORMAL_MAP = texture(noise_n, nuv).rgb;
	NORMAL_MAP_DEPTH = nm_depth;
}

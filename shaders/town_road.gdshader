shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, depth_draw_opaque;

// Đường phố và quảng trường lát đá cuội (Island._road_strip, _plaza): đá quét ảnh theo toạ độ thế giới (hai dải chồng lên nhau thì
// vẫn liền một mặt đá), đất và cỏ lấp kẽ, vệt bánh xe mài nhẵn, chỗ trũng đọng nước; ra mép đá thưa dần rồi thành lề đất có rãnh
// bánh xe và sỏi, lề tan vào mặt đất của đảo bằng cách bỏ điểm ảnh (alpha scissor, không cần sắp xếp trong suốt).
// UV = (ngang, dọc) mét, ngang 0 ở tim đường. UV2.x = nửa bề rộng phần lát đá; UV2.y = 1 với quảng trường tròn (không có vệt bánh).

uniform sampler2D a_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;     // đá cuội tròn
uniform sampler2D a_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D b_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;     // đá cuội cũ, rêu
uniform sampler2D b_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D d_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;     // đất lẫn sỏi
uniform sampler2D d_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_a : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 stone_tint : source_color = vec3(1.0);
uniform vec3 dirt_tint : source_color = vec3(1.0, 0.97, 0.92);

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// Bỏ mảng sáng tối, cao thấp cỡ nửa mét trở lên có sẵn trong ảnh (chia cho mức mip chỉ còn 8 ô): nhìn từ xa hay từ trên cao, chính
// mảng đó lộ ra thành ô lặp 2 m. Mảng lớn để nhiễu theo toạ độ thế giới lo.
vec4 even(sampler2D t, vec2 uv) {
	vec4 c = texture(t, uv);
	float l = log2(float(textureSize(t, 0).x)) - 3.0;
	vec4 lo = textureLod(t, uv, l);
	vec4 av = textureLod(t, uv, l + 3.0);
	return vec4(c.rgb * clamp(av.rgb / max(lo.rgb, vec3(0.01)), vec3(0.55), vec3(1.8)), clamp(c.a + (av.a - lo.a) * 0.85, 0.0, 1.0));
}

const mat2 ROT = mat2(vec2(0.788, 0.616), vec2(-0.616, 0.788));

void fragment() {
	vec2 p = wpos.xz;
	float big = texture(noise_a, p * 0.021).r;
	float mid = texture(noise_a, p * 0.093 + 0.37).r;
	float fine = texture(noise_a, p * 0.47 + 0.71).r;
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float lat = abs(UV.x);
	float out_m = lat - UV2.x;                                   // > 0: ngoài phần lát đá

	// ---- Đá: hai loại xen mảng, mỗi loại trộn hai bản xoay lệch cho khỏi lặp ô ----
	vec4 c1 = even(a_c, p * 0.50);
	vec3 n1 = texture(a_n, p * 0.50).xyz;
	vec4 c2 = even(b_c, ROT * p * 0.60 + 0.23);
	vec3 n2 = texture(b_n, ROT * p * 0.60 + 0.23).xyz;
	vec2 q1 = n1.xy * 2.0 - 1.0;
	vec2 q2 = n2.xy * 2.0 - 1.0;
	q2 = vec2(q2.x, -q2.y) * ROT * vec2(1.0, -1.0);
	float m = smoothstep(0.40, 0.60, big * 0.65 + mid * 0.35 + (c2.a - c1.a) * 0.30);
	vec4 st = mix(c1, c2 * vec4(1.10, 1.16, 1.22, 1.0), m);
	vec2 sq = mix(q1, q2, m);
	float sr = mix(n1.z, n2.z, m);
	st.rgb = mix(vec3(dot(st.rgb, vec3(0.3, 0.5, 0.2))), st.rgb, 0.8) * vec3(0.70, 0.665, 0.61) * stone_tint * mix(0.70, 1.22, big * 0.5 + mid * 0.5) * mix(0.90, 1.08, fine);

	// ---- Đất lề: hai cỡ chồng nhau ----
	vec4 d1 = texture(d_c, p * 0.46);
	vec4 d2 = texture(d_c, ROT * p * 0.13 + 0.61);
	vec3 dn = texture(d_n, p * 0.46).xyz;
	vec4 dt = vec4(d1.rgb * (0.55 + 0.45 * d2.rgb / vec3(0.213, 0.166, 0.121)), d1.a * 0.7 + d2.a * 0.3);
	dt.rgb = mix(vec3(dot(dt.rgb, vec3(0.3, 0.5, 0.2))), dt.rgb, 0.55) * dirt_tint * mix(0.80, 1.30, mid * 0.6 + big * 0.4);
	vec2 dq = dn.xy * 2.0 - 1.0;

	// ---- Vệt bánh xe: hai rãnh mỗi bên tim đường, lượn nhẹ ----
	float street = 1.0 - UV2.y;
	float wob = (texture(noise_a, vec2(UV.y * 0.012, 0.3)).r - 0.5) * 1.1;
	float r1 = abs(abs(UV.x + wob * 0.5) - 0.78);
	float r2 = abs(out_m - 0.62 + wob * 0.35);
	float rut = street * max(smoothstep(0.22, 0.05, r1), smoothstep(0.17, 0.03, r2)) * smoothstep(0.28, 0.55, mid + 0.12);

	// ---- Đất lấp kẽ đá; đá thưa dần ở mép; vài chỗ bong mất đá ----
	float worn = smoothstep(0.60, 0.74, texture(noise_a, p * 0.051 + 0.83).r * 0.7 + fine * 0.3);
	float fill = 0.16 + 0.20 * mid + smoothstep(-0.55, 0.18, out_m + (fine - 0.5) * 0.5 + (mid - 0.5) * 0.7) * 1.0 + worn * 0.42 - 0.08 * rut;
	float k = smoothstep(fill - 0.07, fill + 0.07, st.a);        // 1 = mặt viên đá, 0 = đất
	vec3 col = mix(dt.rgb * 0.80, st.rgb, k);
	vec2 q = mix(dq * 0.8, sq * 1.15, k);
	float rough = mix(0.95, sr, k);
	// Bánh xe mài đá nhẵn và sẫm; trên lề thì hằn thành rãnh.
	float ground = 1.0 - k;
	col *= 1.0 - rut * mix(0.10, 0.34, ground);
	rough -= rut * k * 0.18;

	// ---- Cỏ, rêu trong kẽ ở mép và chỗ ít người đi ----
	float weed = smoothstep(-0.9, 0.35, out_m + (mid - 0.5) * 1.6) * smoothstep(0.50, 0.66, fine * 0.55 + big * 0.45) * ground;
	col = mix(col, vec3(0.090, 0.115, 0.042) * mix(0.6, 1.5, dt.a), weed * 0.80);

	// ---- Chỗ trũng ẩm: sẫm, bóng; vũng nhỏ phẳng lặng ----
	float low = smoothstep(0.66, 0.78, texture(noise_a, p * 0.037 + 0.17).r * 0.62 + big * 0.18 + mid * 0.20 + rut * 0.05);
	float water = low * smoothstep(0.60, 0.42, mix(dt.a * 0.75, st.a, k) + (1.0 - low) * 0.5);
	col *= mix(1.0, 0.62, low * (0.55 + 0.45 * ground));
	rough = mix(rough, rough * 0.72, low);
	col = mix(col, vec3(0.045, 0.040, 0.032), water * 0.75);
	rough = mix(rough, 0.10, water);
	q *= 1.0 - water;

	// ---- Mép lề tan vào đất ----
	float edge = 1.62 - out_m - (mid - 0.5) * 1.5 - (fine - 0.5) * 0.7 + (dt.a - 0.5) * 0.35;
	if (out_m > 0.2 && edge < 0.32) {
		discard;
	}

	vec3 N = normalize(wnrm);
	vec3 wn = normalize(N + vec3(q.x, 0.0, -q.y) * mix(1.0, 0.4, smoothstep(25.0, 90.0, dist)));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	SPECULAR = mix(0.35, 0.5, water);
	METALLIC = 0.0;
}

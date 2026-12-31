shader_type canvas_item;
// Tên game như muối đọng trên gỗ: rìa khuất gió bị gió gặm, hạt muối bay theo gió sang phải.
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float born = 1.0;          // 0 = chưa có gì, 1 = đọng đủ
uniform float wind = 1.0;

float txt(sampler2D t, vec2 uv) {
	return uv.x < 0.0 || uv.x > 1.0 ? 0.0 : texture(t, uv).a;
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 q = UV / px;                                   // toạ độ theo điểm ảnh
	float a = txt(TEXTURE, UV);
	float lee = a * (1.0 - txt(TEXTURE, UV + vec2(9.0, 1.5) * px));     // sát mép khuất gió của nét chữ
	float fine = texture(noise, q / 90.0).r;
	float wide = texture(noise, q / 620.0 + vec2(TIME * 0.006, 0.0)).r;
	float eat = smoothstep(0.56, 0.70, fine + lee * 0.22 + (wide - 0.5) * 0.30);
	float solid = a * (1.0 - eat * mix(0.10, 0.85, lee));
	// Đọng dần từ trái sang phải lúc mở màn.
	solid *= smoothstep(0.0, 0.16, born * 1.35 - UV.x - (fine - 0.5) * 0.5);
	float dust = 0.0;
	for (int k = 1; k <= 14; k++) {
		float d = float(k) * 9.0;
		vec2 from = UV - vec2(d, d * (0.10 + 0.20 * (wide - 0.5))) * px;
		float src = txt(TEXTURE, from) * (1.0 - txt(TEXTURE, from + vec2(10.0, 1.0) * px));
		float g = texture(noise, (q - vec2(TIME * 95.0 * wind, TIME * 9.0)) / vec2(74.0, 46.0) + float(k) * 0.013).r;
		dust += src * smoothstep(0.55 + 0.008 * float(k), 0.66 + 0.008 * float(k), g) * (1.0 - float(k) / 15.0);
	}
	dust *= 0.9 * smoothstep(0.1, 0.9, born);
	vec3 col = mix(vec3(0.97, 0.95, 0.90), vec3(0.86, 0.86, 0.84), smoothstep(0.40, 0.62, fine));
	COLOR = vec4(col, clamp(max(solid, dust), 0.0, 1.0));
}

shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_disabled;

// Lớp phủ xác tàu (material_overlay): rêu bám mặt hướng lên, hà / vỏ sò lấm tấm ở mạn,
// và một lớp màng xanh mỏng phủ đều. Tính theo toạ độ world nên không cần UV.
uniform vec3 moss_color : source_color = vec3(0.16, 0.30, 0.16);
uniform vec3 moss_dark : source_color = vec3(0.07, 0.15, 0.10);
uniform vec3 barnacle_color : source_color = vec3(0.62, 0.60, 0.52);
uniform float film = 0.28;
uniform float amount = 0.8;          // độ dày rêu trên mặt ngửa

varying vec3 wpos;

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
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float n1 = vnoise(wpos * 0.55);
	float n2 = vnoise(wpos * 2.1 + 13.0);
	float up = clamp(wn.y, 0.0, 1.0);
	// Rêu: dày trên mặt hướng lên, loang lổ theo noise.
	float moss = smoothstep(0.40, 0.70, n1 * 0.7 + n2 * 0.3 + up * 0.35) * (0.35 + 0.65 * up);
	// Hà: chấm nhỏ dày đặc ở mặt đứng (mạn tàu).
	vec3 cell = floor(wpos * 5.5);
	vec3 fp = fract(wpos * 5.5) - 0.5;
	float h = hash3(cell);
	float dotm = (1.0 - smoothstep(0.12, 0.30, length(fp + (vec3(hash3(cell + 3.1), hash3(cell + 7.7), hash3(cell + 1.3)) - 0.5) * 0.5)))
		* step(0.55, h) * (1.0 - up) * smoothstep(0.35, 0.6, n1);
	vec3 col = mix(moss_dark, moss_color, n2);
	col = mix(col, barnacle_color, dotm);
	ALBEDO = col;
	ROUGHNESS = 1.0;
	ALPHA = clamp(film + moss * amount + dotm * 0.9, 0.0, 0.92);
	if (CAMERA_POSITION_WORLD.y > 0.4 && wpos.y < -0.5) {
		// Nhìn từ trên tàu xuống: lớp phủ này vẽ sau mặt biển nên phải tự chìm vào màu nước, chỉ còn bóng mờ dưới sâu.
		vec3 to = wpos - CAMERA_POSITION_WORLD;
		float path = -wpos.y * length(to) / max(-to.y, 0.5);
		ALBEDO = mix(vec3(0.0, 0.012, 0.020), col, exp(-path * 0.16));
		ALPHA = 0.80 * exp(-path * 0.018);
	}
}

shader_type spatial;
render_mode diffuse_burley;

// Địa hình đảo: màu đỉnh (cát / cỏ / đá / đất đã tô sẵn) nhân với chi tiết ảnh chụp theo loại mặt đất.
// Màu đỉnh là sRGB. Loại đất đoán từ màu: xanh lá = cỏ, xám ít bão hoà = đá, còn lại = cát / đất.

uniform sampler2D noise_a : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_d : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_d : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_d : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// Lớp đất (đường đất, sân làng trên lục địa): trọng số = 1 - COLOR.a (mainland.gd ground_color).
uniform sampler2D dirt_d : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

// Vệt nắng dưới nước (DiveSite.caustic_tex) cho đáy đảo, đáy lục địa và đáy biển khơi (scripts/sea_floor.gd).
uniform sampler2D caustic : hint_default_black, filter_linear_mipmap, repeat_enable;

varying vec3 wpos;
varying vec3 wnrm;

vec3 to_linear(vec3 c) {
	return pow(max(c, vec3(0.0)), vec3(2.2));
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 c = COLOR.rgb;
	float mx = max(c.r, max(c.g, c.b));
	float mn = min(c.r, min(c.g, c.b));
	float sat = mx - mn;
	float grassy = clamp((c.g - max(c.r, c.b)) * 8.0, 0.0, 1.0);
	float rocky = (1.0 - grassy) * (1.0 - smoothstep(0.07, 0.16, sat)) * (1.0 - smoothstep(0.62, 0.78, mx));
	// Đáy sâu bằng phẳng màu xám: bùn cát phủ từng mảng lên nền đá, không phải một tấm đá lặp hoa văn tới chân trời.
	if (wpos.y < -8.0) {
		float silt = texture(noise_a, wpos.xz * 0.031 + 0.23).r * 0.65 + texture(noise_a, wpos.xz * 0.009).r * 0.35;
		rocky *= mix(1.0, smoothstep(0.50, 0.60, silt), smoothstep(0.80, 0.93, wnrm.y) * smoothstep(-8.0, -11.0, wpos.y));
	}
	// Vách dốc thì là đá dù màu gì.
	rocky = max(rocky, smoothstep(0.72, 0.55, wnrm.y));
	grassy *= 1.0 - rocky;
	float sandy = clamp(1.0 - grassy - rocky, 0.0, 1.0);
	float dirty = clamp(1.0 - COLOR.a, 0.0, 1.0) * (1.0 - smoothstep(0.72, 0.55, wnrm.y));
	grassy *= 1.0 - dirty;
	rocky *= 1.0 - dirty;
	sandy *= 1.0 - dirty;

	float macro = texture(noise_a, wpos.xz * 0.011).r;
	float macro2 = texture(noise_a, wpos.xz * 0.047 + vec2(0.41, 0.17)).r;
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	// Gần thì thấy từng hạt; xa thì lấy mẫu thưa hơn cho khỏi lặp ô.
	float far_k = smoothstep(18.0, 90.0, dist);

	vec3 det = vec3(0.0);
	vec3 nrm = vec3(0.0);
	if (sandy > 0.001) {
		vec3 d = mix(texture(sand_d, wpos.xz * 0.28).rgb, texture(sand_d, wpos.xz * 0.047).rgb, far_k) / 0.75;
		det += mix(vec3(1.0), d, 0.85) * sandy;
		nrm += texture(sand_n, wpos.xz * 0.28).rgb * sandy;
	}
	if (grassy > 0.001) {
		vec3 d = mix(texture(grass_d, wpos.xz * 0.36).rgb, texture(grass_d, wpos.xz * 0.061).rgb, far_k) / 0.75;
		det += mix(vec3(1.0), d, 0.9) * grassy;
		nrm += texture(grass_n, wpos.xz * 0.36).rgb * grassy;
	}
	if (rocky > 0.001) {
		// Chiếu từ hai phía đứng để vách đá không bị kéo sọc.
		vec2 ruv = abs(wnrm.x) > abs(wnrm.z) ? wpos.zy : wpos.xy;
		ruv = mix(ruv, wpos.xz, smoothstep(0.78, 0.92, wnrm.y));
		vec3 d = mix(texture(rock_d, ruv * 0.16).rgb, texture(rock_d, ruv * 0.037).rgb, far_k * 0.8) / 0.75;
		det += d * rocky;
		nrm += texture(rock_n, ruv * 0.16).rgb * rocky;
	}
	if (dirty > 0.001) {
		// Ảnh đất chia cho màu trung bình của chính nó (mip nhỏ nhất) = chi tiết, tông màu vẫn theo màu đỉnh.
		vec3 avg = max(textureLod(dirt_d, vec2(0.5), 12.0).rgb, vec3(0.05));
		vec3 d = mix(texture(dirt_d, wpos.xz * 0.22).rgb, texture(dirt_d, wpos.xz * 0.05).rgb, far_k) / avg;
		det += mix(vec3(1.0), d, 0.9) * dirty;
		nrm += texture(dirt_n, wpos.xz * 0.22).rgb * dirty;
	}
	float rest = 1.0 - sandy - grassy - rocky - dirty;
	if (rest > 0.001) {
		det += vec3(1.0) * rest;
		nrm += vec3(0.5, 0.5, 1.0) * rest;
	}

	vec3 lin = to_linear(c * det);
	lin *= mix(0.84, 1.10, macro) * mix(0.92, 1.08, macro2);
	// Cỏ ngả vàng úa từng mảng; cát có vệt ẩm sẫm hơn.
	lin = mix(lin, lin * vec3(1.22, 1.03, 0.68), grassy * smoothstep(0.52, 0.8, macro2) * 0.45);
	lin *= 1.0 - sandy * smoothstep(0.55, 0.8, macro2) * 0.12;
	// Cát sát mép nước sẫm và bóng vì ướt.
	float wet = sandy * (1.0 - smoothstep(0.1, 0.9, wpos.y));

	// Gân cát dưới nước: sóng gợn chạy theo một hướng, bị nhiễu bẻ cong; mờ dần theo khoảng cách.
	float uw = sandy * smoothstep(-0.5, -1.6, wpos.y) * (1.0 - smoothstep(25.0, 70.0, dist)) * (1.0 - 0.85 * smoothstep(9.0, 24.0, -wpos.y));
	if (uw > 0.001) {
		vec2 rd = normalize(vec2(0.83, 0.56));
		float warp = texture(noise_a, wpos.xz * 0.013).r;
		float ph = dot(wpos.xz, rd) * 2.3 + warp * 22.0;
		float crest = sin(ph) + 0.35 * sin(ph * 2.0 + 0.8);
		float slope_r = (cos(ph) + 0.7 * cos(ph * 2.0 + 0.8)) * 0.4 * uw;
		vec3 wn = normalize(wnrm + vec3(rd.x, 0.0, rd.y) * slope_r);
		NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
		lin *= 1.0 + crest * 0.07 * uw;
	}

	// Dưới nước: lưới nắng trôi trên đáy (mờ dần tới ~26 m), đáy càng sâu càng tối và ngả xanh.
	float dep = -wpos.y;
	if (dep > 0.6 && dist < 110.0) {
		float ck = smoothstep(0.6, 2.0, dep) * exp(-dep * 0.075) * smoothstep(0.2, 0.75, wnrm.y) * (1.0 - smoothstep(60.0, 110.0, dist));
		float c1 = texture(caustic, wpos.xz * 0.050 + vec2(TIME * 0.011, TIME * 0.007)).r;
		float c2 = texture(caustic, wpos.xz * 0.063 + vec2(-TIME * 0.009, TIME * 0.012)).r;
		lin *= 1.0 + (min(c1, c2) * 5.5 + c1 * c2 * 2.0) * ck;
	}
	lin *= mix(vec3(1.0), vec3(0.30, 0.46, 0.52), smoothstep(12.0, 48.0, dep));

	ALBEDO = lin * (1.0 - wet * 0.35);
	ROUGHNESS = mix(mix(0.96, 0.86, rocky), 0.42, wet);
	SPECULAR = 0.3;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = (0.8 + rocky * 0.9) * (1.0 - far_k * 0.6);
}

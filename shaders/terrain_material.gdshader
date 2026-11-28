shader_type spatial;
render_mode diffuse_burley;

// Địa hình đảo: màu đỉnh (cát / cỏ / đá / đất đã tô sẵn) + chi tiết theo loại mặt đất.
// Màu đỉnh là sRGB. Loại đất đoán từ màu: xanh lá = cỏ, xám ít bão hoà = đá, còn lại = cát / đất.

uniform sampler2D noise_a : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_n : hint_normal, filter_linear_mipmap, repeat_enable;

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
	float sandy = clamp(1.0 - grassy - rocky, 0.0, 1.0);

	float macro = texture(noise_a, wpos.xz * 0.011).r;
	// Một mẫu nhiễu tần số cao dùng chung: cỏ (kéo dài thành vệt), cát (hạt), đá (vân lớp theo chiều dốc).
	vec2 ruv = abs(wnrm.x) > abs(wnrm.z) ? wpos.zy : wpos.xy;
	vec2 duv = rocky > 0.5 ? vec2(ruv.x * 0.22, ruv.y * 1.3) : (grassy > 0.5 ? wpos.xz * vec2(2.3, 0.6) : wpos.xz * 4.1);
	float fine = texture(noise_a, duv).r;
	float blades = fine;
	float grains = fine;
	float strata = fine;
	float macro2 = macro;
	vec3 lin = to_linear(c);
	float det = 1.0;
	det *= mix(1.0, mix(0.72, 1.12, blades) * mix(0.85, 1.05, macro2), grassy);
	det *= mix(1.0, mix(0.9, 1.06, grains) * mix(0.93, 1.04, macro2), sandy);
	det *= mix(1.0, mix(0.7, 1.12, strata), rocky);
	lin *= det * mix(0.9, 1.06, macro);
	// Cỏ ngả vàng úa từng mảng cho đỡ đều màu.
	lin = mix(lin, lin * vec3(1.18, 1.02, 0.72), grassy * smoothstep(0.55, 0.85, macro) * 0.35);

	ALBEDO = lin;
	ROUGHNESS = mix(0.96, 0.9, rocky);
	vec2 nuv = mix(wpos.xz * 0.9, ruv * 0.5, rocky);
	NORMAL_MAP = texture(noise_n, nuv).rgb;
	NORMAL_MAP_DEPTH = 0.35 + rocky * 1.2 + grassy * 0.5;
}

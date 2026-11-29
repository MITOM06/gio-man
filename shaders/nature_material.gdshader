shader_type spatial;
render_mode cull_back, diffuse_burley;

// Chất liệu cho cây, đá, bụi, cỏ (Kenney Nature Kit — vốn là màu phẳng).
// kind: 0 tán lá / cỏ, 1 vỏ cây, 2 đá, 3 gỗ cắt / gỗ, 4 đất, 5 màu trơn (hoa, nấm...)

uniform int kind = 0;
uniform vec3 color_a : source_color = vec3(0.24, 0.40, 0.16);
uniform vec3 color_b : source_color = vec3(0.16, 0.30, 0.12);
uniform sampler2D noise_a : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_d : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 wnrm;

varying vec3 wpos;
varying vec3 opos;
varying vec3 onrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	opos = VERTEX;
	onrm = NORMAL;
	wnrm = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 an = abs(normalize(onrm));
	vec2 uv_side = an.x > an.z ? opos.zy : opos.xy;
	vec2 uv = an.y > 0.6 ? opos.xz : uv_side;
	// Biến thiên theo vị trí trong thế giới: mỗi cây / mỗi vùng một sắc hơi khác.
	float macro = texture(noise_a, wpos.xz * 0.012).r;
	float micro = texture(noise_a, uv * 2.2 + wpos.xz * 0.05).r;
	float fade = clamp(1.0 - length(VERTEX) / 120.0, 0.0, 1.0);   // xa thì bỏ vân pháp tuyến
	vec3 col;
	float rough = 0.9;
	float depth = 0.5;
	vec2 nuv = uv * 1.5;
	if (kind == 0) {
		col = mix(color_a, color_b, smoothstep(0.25, 0.75, macro));
		col *= mix(0.78, 1.08, micro);
		// Lá phía dưới tối hơn (tán tự che bóng).
		col *= mix(0.72, 1.0, smoothstep(-0.4, 0.6, normalize(onrm).y));
		rough = 0.8;
		depth = 0.7;
		nuv = uv * 3.0;
	} else if (kind == 1) {
		vec2 guv = vec2(uv_side.x * 6.0, uv_side.y * 0.6);
		float g = texture(noise_a, guv).r;
		col = mix(color_b, color_a, smoothstep(0.2, 0.8, g)) * mix(0.85, 1.05, macro);
		depth = 1.4;
		nuv = guv;
	} else if (kind == 2) {
		float strata = texture(noise_a, vec2(uv.x * 0.6, uv.y * 3.0)).r;
		col = mix(color_b, color_a, smoothstep(0.15, 0.85, micro * 0.6 + strata * 0.4));
		col *= mix(0.88, 1.06, macro);
		// Vân đá ảnh chụp theo toạ độ thế giới: tảng to tảng nhỏ đều cùng cỡ hạt.
		vec3 wn = abs(normalize(wnrm));
		vec2 ruv = wn.y > 0.7 ? wpos.xz : (wn.x > wn.z ? wpos.zy : wpos.xy);
		vec3 grain = texture(rock_d, ruv * 0.33).rgb / 0.75;
		col *= mix(vec3(1.0), pow(grain, vec3(2.2)), 0.85);
		// Rêu ở mặt trên.
		float moss = smoothstep(0.55, 0.9, normalize(onrm).y) * smoothstep(0.45, 0.7, macro);
		col = mix(col, vec3(0.20, 0.28, 0.13), moss * 0.55);
		rough = 0.92;
		depth = 1.4;
		nuv = ruv * 0.33;
	} else if (kind == 3) {
		vec2 guv = an.y > 0.6 ? opos.xz * 3.0 : vec2(uv_side.x * 5.0, uv_side.y * 0.5);
		float g = texture(noise_a, guv).r;
		col = mix(color_b, color_a, g) ;
		depth = 0.9;
		nuv = guv;
	} else if (kind == 4) {
		col = mix(color_b, color_a, micro) * mix(0.9, 1.05, macro);
		depth = 0.8;
	} else {
		col = mix(color_a, color_b, micro * 0.5);
		rough = 0.7;
		depth = 0.3;
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	if (fade > 0.0) {
		NORMAL_MAP = kind == 2 ? texture(rock_n, nuv).rgb : texture(noise_n, nuv).rgb;
		NORMAL_MAP_DEPTH = depth * fade;
	}
}

shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// Rương, thùng, kiện hàng, bó ván trôi hoặc chìm (scripts/salvage_kit.gd).
// COLOR.rgb = màu (sRGB); COLOR.a = chất liệu: 1 gỗ, 0,8 sắt, 0,6 đồng, 0,4 vải, 0,2 dây thừng. UV tính bằng mét, u dọc thớ.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float wet = 1.0;            // 1 = vừa vớt lên, sẫm và bóng nước
uniform float slime = 0.0;          // rêu, bùn, hà bám (đồ nằm đáy lâu năm)
uniform float line = -10.0;         // dưới mức này (toạ độ của món đồ) luôn ngập: sẫm hơn, có rong

#include "res://shaders/sea_light.gdshaderinc"

varying vec3 lp;
varying vec3 ln;
varying vec3 wp;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float id = COLOR.a;
	vec3 c = COLOR.rgb;
	float n = texture(noise, UV * 0.7 + 0.13).r;
	float n2 = texture(noise, lp.xy * 0.9 + lp.zx * 0.7).r;
	float rough = 0.8;
	float metal = 0.0;
	vec3 nm = vec3(0.5, 0.5, 1.0);
	float nd = 0.0;
	if (id > 0.9) {
		vec3 g = texture(grain, UV * vec2(0.55, 1.3)).rgb / 0.82;
		c *= mix(vec3(1.0), g, 0.9);
		c *= 0.86 + 0.28 * n;
		nm = texture(grain_n, UV * vec2(0.55, 1.3)).rgb;
		nd = 1.0;
	} else if (id > 0.7) {
		c = mix(c * mix(0.8, 1.5, n), vec3(0.34, 0.17, 0.08), smoothstep(0.45, 0.72, n2) * 0.75);
		rough = mix(0.42, 0.85, smoothstep(0.4, 0.7, n2));
		metal = mix(0.7, 0.15, smoothstep(0.4, 0.7, n2));
	} else if (id > 0.5) {
		c *= mix(0.75, 1.2, n);
		rough = 0.34;
		metal = 0.85;
	} else if (id > 0.3) {
		// Vải bố: sợi ngang dọc, vết ố.
		vec2 th = UV * 210.0;
		float weave = 0.5 + 0.25 * sin(th.x) + 0.25 * sin(th.y);
		c *= (0.84 + 0.2 * weave) * (0.82 + 0.34 * n2);
		rough = 0.92;
	} else {
		c *= 0.72 + 0.45 * step(0.45, fract(UV.x * 26.0 + UV.y * 9.0));
		rough = 0.95;
	}
	vec3 lin = pow(max(c, vec3(0.0)), vec3(2.2));
	float soak = max(wet, smoothstep(line + 0.05, line - 0.03, lp.y));
	lin *= mix(1.0, 0.56, soak * (1.0 - metal * 0.6));
	rough = mix(rough, rough * 0.42, soak);
	// Rong rêu: mặt ngửa và chỗ trũng; hà trắng lấm tấm.
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float mos = max(slime, smoothstep(line, line - 0.12, lp.y) * 0.55) * smoothstep(0.36, 0.66, n2 + wn.y * 0.16);
	lin = mix(lin, pow(vec3(0.27, 0.33, 0.17) * (0.7 + 0.6 * n), vec3(2.2)), mos * 0.85);
	float barn = slime * smoothstep(0.80, 0.86, texture(noise, lp.xy * 5.0 + lp.zz * 3.7).r) * step(0.5, n2);
	lin = mix(lin, vec3(0.50, 0.48, 0.42), barn);
	rough = mix(rough, 0.9, max(mos, barn));
	metal *= 1.0 - max(mos, barn);
	if (wp.y < -0.6) {
		lin = sea_light(lin, wp, wn.y, length(wp - CAMERA_POSITION_WORLD));
	}
	ALBEDO = lin;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.5;
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = nd;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}

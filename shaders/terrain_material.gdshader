shader_type spatial;
render_mode diffuse_burley;

// Mặt đất đảo, lục địa, đáy nông: mười lớp ảnh chụp chồng lên nhau theo độ cao, độ dốc, khoảng cách mép nước, tán cây.
// Màu đỉnh (sRGB, alpha < 1 = đất nện) nói ở đó là gì (cát / cỏ / đá / đất / tuyết / tro) và giữ sắc riêng của từng vùng;
// chỗ giáp nhau thì lớp nào nhô cao hơn (độ cao trong ảnh) thắng, nên mép là cát lấp kẽ cỏ, đá trồi khỏi đất chứ không mờ dần.
// Ảnh do tools/nature/ground.py gói: <lớp>_c = màu + độ cao (alpha), <lớp>_n = pháp tuyến x, y + độ nhám.

#include "res://shaders/ground_tone.gdshaderinc"
#include "res://shaders/sea_light.gdshaderinc"

uniform sampler2D noise_a : hint_default_white, filter_linear_mipmap, repeat_enable;

uniform sampler2D sand_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pebble_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pebble_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D litter_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D litter_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mossrock_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mossrock_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scree_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scree_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lava_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lava_n : filter_linear_mipmap_anisotropic, repeat_enable;

// Dưới nước (đáy đảo, đáy lục địa, đáy biển khơi scripts/sea_floor.gd): gân cát, vụn san hô, lớp tảo bám đá (tools/sea/tex.py).
uniform sampler2D ripple : filter_linear_mipmap_anisotropic, repeat_enable;                    // R, G pháp tuyến, B độ cao
uniform sampler2D rubble_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rubble_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grow_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grow_n : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 wpos;
varying vec3 wnrm;
varying float shade_k;      // tán cây che trên đầu (CUSTOM0.r, không có thì 0)
varying vec3 bed_k;         // đáy biển khơi (CUSTOM0.gba): vụn san hô, sỏi đá, bùn thực vật

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	shade_k = CUSTOM0.r;
	bed_k = CUSTOM0.gba;
}

const mat2 ROT = mat2(vec2(0.829, 0.559), vec2(-0.559, 0.829));

// Một lớp chiếu theo mặt phẳng p (mét). Gần lấy ảnh dày, xa lấy ảnh thưa đã xoay; mỗi cỡ còn nhân nhẹ sắc của cỡ kia cho khỏi lặp gạch.
void lay(sampler2D ct, sampler2D nt, vec2 p, float s, float k, vec3 avg, out vec4 c, out vec3 n) {
	vec4 a = texture(ct, p * s);
	vec4 b = texture(ct, ROT * p * s * 0.19 + 0.37);
	c.rgb = (mix(a.rgb * mix(vec3(1.0), b.rgb / avg, 0.40), b.rgb, k)) / avg;
	c.a = mix(a.a * 0.75 + b.a * 0.25, b.a, k);
	n = vec3(0.0);
	if (k < 0.99) {
		n += (texture(nt, p * s).xyz * vec3(2.0, 2.0, 1.0) - vec3(1.0, 1.0, 0.0)) * (1.0 - k);
	}
	if (k > 0.01) {
		vec3 q = texture(nt, ROT * p * s * 0.19 + 0.37).xyz * vec3(2.0, 2.0, 1.0) - vec3(1.0, 1.0, 0.0);
		n += vec3(vec2(q.x, -q.y) * ROT * vec2(1.0, -1.0), q.z) * k;
	}
}

// Lớp mới (trọng số w, độ cao hn) đè lên lớp đang có (độ cao ho): chỗ nhô cao hơn thắng.
float over(float w, float hn, float ho) {
	return smoothstep(0.32, 0.68, w + (hn - ho) * 3.2 * w * (1.0 - w));
}

void fragment() {
	vec3 c = COLOR.rgb;
	vec3 lc = srgb_lin(c);
	float mx = max(c.r, max(c.g, c.b));
	float mn = min(c.r, min(c.g, c.b));
	float sat = mx - mn;
	float up = normalize(wnrm).y;
	float y = wpos.y;
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float k = smoothstep(16.0, 75.0, dist);

	float big = texture(noise_a, wpos.xz * 0.0072).r;
	float mid = texture(noise_a, wpos.xz * 0.031 + vec2(0.41, 0.17)).r;
	float small = texture(noise_a, wpos.xz * 0.19 + vec2(0.13, 0.71)).r;
	float jag = (mid - 0.5) * 0.9 + (small - 0.5) * 0.7;      // làm răng cưa mọi đường ranh

	// ---- Ở đây là gì (đọc màu đỉnh) ----
	float wsnow = smoothstep(0.015, 0.06, c.b - c.r) * smoothstep(0.52, 0.66, mx) * smoothstep(-1.2, -0.2, y);
	float wice = smoothstep(0.17, 0.27, c.b - c.r) * smoothstep(-1.2, -0.2, y);
	float wlava = smoothstep(0.36, 0.25, mx) * smoothstep(0.16, 0.08, sat);
	float red = smoothstep(0.10, 0.20, c.r - c.g) * smoothstep(0.5, 0.4, mx);      // vệt đỏ quanh miệng núi lửa
	wlava = max(wlava, red);
	float wgrass = smoothstep(-0.045, 0.05, c.g - c.r) * smoothstep(0.03, 0.09, c.g - c.b) * (1.0 - wlava) * (1.0 - wsnow);
	float grey = (1.0 - smoothstep(0.07, 0.14, sat)) * (1.0 - smoothstep(0.62, 0.78, mx)) * (1.0 - wlava);
	// Đáy sâu bằng phẳng màu xám: bùn cát phủ từng mảng lên nền đá, không phải một tấm đá lặp hoa văn tới chân trời.
	if (y < -8.0) {
		float silt = texture(noise_a, wpos.xz * 0.031 + 0.23).r * 0.65 + texture(noise_a, wpos.xz * 0.009).r * 0.35;
		grey *= mix(1.0, smoothstep(0.50, 0.60, silt), smoothstep(0.80, 0.93, up) * smoothstep(-8.0, -11.0, y));
	} else {
		grey *= max(smoothstep(0.95, 0.86, up), smoothstep(5.0, 11.0, y));      // cát sẫm ở chỗ thấp và phẳng vẫn là cát
	}
	// Vách dốc thì là đá dù màu gì; mép răng cưa theo nhiễu.
	float wrock = max(grey, smoothstep(0.80, 0.66, up + jag * 0.10));
	float wdirt = clamp(1.0 - COLOR.a, 0.0, 1.0);
	wdirt = max(wdirt, smoothstep(0.065, 0.10, c.r - c.g) * smoothstep(0.72, 0.60, mx) * smoothstep(1.2, 2.2, y) * (1.0 - red) * (1.0 - wsnow));
	wdirt *= 1.0 - smoothstep(0.80, 0.62, up);
	// "Cát" ở cao hay trên dốc là sỏi vụn và đất trơ.
	float wscree = max(smoothstep(5.5, 10.0, y + jag * 4.0), smoothstep(0.90, 0.80, up) * smoothstep(1.5, 3.0, y));
	wscree = max(wscree, smoothstep(0.90, 0.80, up + jag * 0.10) * 0.75 * step(1.5, y));

	// ---- Chồng lớp ----
	vec4 t;
	vec3 tn;
	vec3 lin;
	float hgt;
	vec3 g = vec3(0.0);       // pháp tuyến lệch, không gian thế giới
	float rough;

	// 1. Nền: cát (kèm cát mịn ẩm ở thấp).
	lay(sand_c, sand_n, wpos.xz, 0.34, k, vec3(0.419, 0.369, 0.309), t, tn);
	vec3 stint = clamp(lc / vec3(0.736, 0.612, 0.362), vec3(0.10), vec3(1.25));
	lin = t.rgb * mix(vec3(0.40, 0.345, 0.255) * mix(0.86, 1.08, big), vec3(0.40, 0.345, 0.255) * stint, 0.80);
	hgt = t.a * 0.7;
	g = vec3(tn.x, 0.0, -tn.y) * 0.9;
	rough = mix(0.80, 1.0, tn.z);
	float sandy = 1.0;

	// 2. Sỏi vụn / đất trơ.
	float w = wscree * (1.0 - wsnow);
	if (w > 0.01) {
		lay(scree_c, scree_n, wpos.xz, 0.36, k, vec3(0.164, 0.134, 0.099), t, tn);
		float m = over(w, t.a, hgt);
		lin = mix(lin, t.rgb * vec3(0.150, 0.122, 0.086) * mix(vec3(1.0), clamp(lc / vec3(0.19, 0.17, 0.12), vec3(0.5), vec3(1.6)), 0.45), m);
		g = mix(g, vec3(tn.x, 0.0, -tn.y) * 1.1, m);
		hgt = mix(hgt, t.a, m);
		rough = mix(rough, mix(0.8, 1.0, tn.z), m);
		sandy *= 1.0 - m;
	}

	// 3. Cỏ.
	w = clamp(wgrass * 1.12 + jag * 0.55 * wgrass * (1.0 - wgrass) * 4.0, 0.0, 1.0);
	float grassm = 0.0;
	if (w > 0.01) {
		lay(grass_c, grass_n, wpos.xz, 0.38, k, vec3(0.290, 0.251, 0.135), t, tn);
		float m = over(w, t.a, hgt);
		vec3 gl = dot(t.rgb, vec3(0.3, 0.5, 0.2)) * mix(vec3(1.0), t.rgb / max(dot(t.rgb, vec3(0.3, 0.5, 0.2)), 0.05), 0.55) * meadow(lc, big, mid);
		lin = mix(lin, gl, m);
		g = mix(g, vec3(tn.x, 0.0, -tn.y) * 1.25, m);
		hgt = mix(hgt, t.a, m);
		rough = mix(rough, 0.95, m);
		sandy *= 1.0 - m;
		grassm = m;
	}

	// 4. Lá mục dưới tán.
	w = clamp(shade_k * 1.25 + jag * 0.9 * min(shade_k * 3.0, 1.0) - 0.08, 0.0, 1.0) * (1.0 - wsnow) * smoothstep(1.0, 2.2, y);
	if (w > 0.01) {
		lay(litter_c, litter_n, wpos.xz, 0.42, k, vec3(0.187, 0.115, 0.069), t, tn);
		float m = over(w, t.a, hgt) * 0.92;
		lin = mix(lin, t.rgb * mix(vec3(0.128, 0.096, 0.064), vec3(0.086, 0.080, 0.044), smoothstep(0.35, 0.7, mid)), m);
		g = mix(g, vec3(tn.x, 0.0, -tn.y) * 1.2, m);
		hgt = mix(hgt, t.a, m);
		rough = mix(rough, 0.93, m);
		sandy *= 1.0 - m;
	}

	// 5. Tro và dung nham nguội.
	if (wlava > 0.01) {
		lay(lava_c, lava_n, up > 0.75 ? wpos.xz : (abs(wnrm.x) > abs(wnrm.z) ? wpos.zy : wpos.xy), 0.21, k, vec3(0.015, 0.012, 0.010), t, tn);
		float m = over(wlava, t.a, hgt);
		lin = mix(lin, t.rgb * mix(vec3(0.034, 0.031, 0.029), vec3(0.120, 0.042, 0.024), red) * mix(0.75, 1.35, big), m);
		g = mix(g, vec3(tn.x, 0.0, -tn.y) * 1.4, m);
		hgt = mix(hgt, t.a, m);
		rough = mix(rough, mix(0.72, 1.0, tn.z), m);
		sandy *= 1.0 - m;
	}

	// 6. Đá: chiếu ba mặt, chỗ ẩm và mặt nghiêng vừa có rêu bám.
	w = wrock * (1.0 - wlava * 0.85) * (1.0 - wsnow);
	if (w > 0.01) {
		vec3 an = pow(abs(normalize(wnrm + vec3(jag, 0.0, -jag) * 0.15)), vec3(5.0));
		an /= an.x + an.y + an.z;
		vec4 rc = vec4(0.0);
		vec3 rg = vec3(0.0);
		float rr = 0.0;
		float ws = 0.0;
		if (an.x > 0.12) {
			lay(rock_c, rock_n, vec2(wpos.z, -y), 0.16, k * 0.85, vec3(0.200, 0.153, 0.119), t, tn);
			rc += t * an.x; rg += vec3(0.0, tn.y, tn.x) * an.x; rr += tn.z * an.x; ws += an.x;
		}
		if (an.z > 0.12) {
			lay(rock_c, rock_n, vec2(wpos.x, -y), 0.16, k * 0.85, vec3(0.200, 0.153, 0.119), t, tn);
			rc += t * an.z; rg += vec3(tn.x, tn.y, 0.0) * an.z; rr += tn.z * an.z; ws += an.z;
		}
		if (an.y > 0.12) {
			lay(mossrock_c, mossrock_n, wpos.xz, 0.17, k * 0.85, vec3(0.129, 0.092, 0.045), t, tn);
			t.rgb = mix(vec3(dot(t.rgb, vec3(0.33))), t.rgb, 0.35);
			rc += t * an.y; rg += vec3(tn.x, 0.0, -tn.y) * an.y; rr += tn.z * an.y; ws += an.y;
		}
		rc /= ws; rg /= ws; rr /= ws;
		rc.rgb = mix(vec3(dot(rc.rgb, vec3(0.33))), rc.rgb, 0.55);
		// Tầng đá nằm ngang và vệt nước chảy.
		float strata = texture(noise_a, vec2((wpos.x + wpos.z) * 0.004, y * 0.045 + mid * 0.12)).r;
		vec3 tone = mix(vec3(0.125, 0.112, 0.094), vec3(0.205, 0.187, 0.160), smoothstep(0.28, 0.72, strata * 0.7 + big * 0.3));
		tone *= mix(vec3(1.0), clamp(lc / vec3(0.181, 0.164, 0.141), vec3(0.45), vec3(1.7)), 0.5 * grey);
		float moss = smoothstep(0.42, 0.72, mid * 0.7 + rc.a * 0.3) * smoothstep(0.25, 0.6, up) * smoothstep(1.5, 5.0, y) * (1.0 - smoothstep(120.0, 220.0, y)) * (1.0 - smoothstep(0.0, 0.05, c.b - c.r));
		vec3 rl = mix(rc.rgb * tone, vec3(rc.a * 0.6 + 0.5) * vec3(0.058, 0.066, 0.026), moss * 0.7);
		float m = over(w, rc.a * 1.15, hgt);
		lin = mix(lin, rl, m);
		g = mix(g, rg * 1.7, m);
		hgt = mix(hgt, rc.a, m);
		rough = mix(rough, mix(0.72, 1.0, rr), m);
		sandy *= 1.0 - m;
	}

	// 7. Đất nện: đường, sân.
	w = clamp(wdirt + jag * 0.8 * wdirt * (1.0 - wdirt) * 4.0, 0.0, 1.0);
	if (w > 0.01) {
		lay(dirt_c, dirt_n, wpos.xz, 0.30, k, vec3(0.395, 0.244, 0.147), t, tn);
		float m = over(w, t.a, hgt * 0.9);
		t.rgb = mix(vec3(dot(t.rgb, vec3(0.33))), t.rgb, 0.6);
		vec3 dt = vec3(0.175, 0.128, 0.084) * mix(vec3(1.0), clamp(lc / vec3(0.24, 0.15, 0.07), vec3(0.6), vec3(1.5)), 0.6) * mix(0.82, 1.10, mid);
		lin = mix(lin, t.rgb * dt, m);
		g = mix(g, vec3(tn.x, 0.0, -tn.y), m);
		hgt = mix(hgt, t.a, m);
		rough = mix(rough, 0.95, m);
		sandy *= 1.0 - m;
		// Sân phố, trại, đường làng (alpha màu đỉnh): sỏi vãi từng đám, chỗ dẫm mòn sáng, chỗ trũng ẩm sẫm và nhẵn, cỏ dại
		// sót lại nơi ít người đi. Không có thì cả phố là một tấm đất trơn như bãi cát.
		float yard = m * smoothstep(0.25, 0.75, 1.0 - COLOR.a) * smoothstep(1.0, 1.8, y);
		if (yard > 0.01) {
			float n1 = texture(noise_a, wpos.xz * 0.057 + vec2(0.63, 0.29)).r;
			float n2 = texture(noise_a, wpos.xz * 0.46 + vec2(0.11, 0.87)).r;
			lin *= mix(1.0, mix(0.74, 1.20, n1 * 0.6 + n2 * 0.4), yard);
			lay(scree_c, scree_n, wpos.xz, 0.52, k, vec3(0.164, 0.134, 0.099), t, tn);
			float gv = over(yard * smoothstep(0.44, 0.66, n1 * 0.6 + n2 * 0.4) * 0.85, t.a, hgt);
			// Viên sỏi vôi trong ảnh sáng gấp 3-4 lần nền: nén lại, không thì sân lấm tấm trắng như rác.
			vec3 sc = t.rgb / (1.0 + 0.55 * max(dot(t.rgb, vec3(0.333)) - 1.0, 0.0));
			lin = mix(lin, sc * vec3(0.160, 0.134, 0.101), gv);
			g = mix(g, vec3(tn.x, 0.0, -tn.y) * 1.2, gv);
			hgt = mix(hgt, t.a, gv);
			float weed = yard * smoothstep(0.54, 0.70, big * 0.40 + n1 * 0.20 + small * 0.40);
			if (weed > 0.01) {
				lay(grass_c, grass_n, wpos.xz, 0.55, k, vec3(0.290, 0.251, 0.135), t, tn);
				float gm = over(weed * 0.75, t.a, hgt);
				lin = mix(lin, dot(t.rgb, vec3(0.3, 0.5, 0.2)) * vec3(0.098, 0.112, 0.046) * mix(0.8, 1.25, mid), gm);
				g = mix(g, vec3(tn.x, 0.0, -tn.y) * 1.2, gm);
			}
			float damp = yard * smoothstep(0.62, 0.76, mid * 0.65 + big * 0.35 - (hgt - 0.5) * 0.08);
			lin *= mix(1.0, 0.58, damp);
			rough = mix(rough, 0.72, damp);
			float pool = damp * smoothstep(0.76, 0.82, mid * 0.65 + big * 0.35 - (hgt - 0.5) * 0.22);
			lin = mix(lin, vec3(0.040, 0.036, 0.029), pool * 0.7);
			rough = mix(rough, 0.14, pool);
			g *= 1.0 - pool;
		}
	}

	// 8. Tuyết, băng.
	float snowm = 0.0;
	if (wsnow > 0.01) {
		lay(snow_c, snow_n, wpos.xz, 0.27, k, vec3(0.379, 0.379, 0.385), t, tn);
		snowm = over(wsnow * (1.0 - smoothstep(0.74, 0.60, up + jag * 0.08) * 0.8), t.a * 0.6 + 0.4, hgt);
		vec3 sl = mix(vec3(1.0), t.rgb, 0.45) * vec3(0.56, 0.605, 0.67) * mix(vec3(1.0), clamp(lc / vec3(0.61, 0.66, 0.755), vec3(0.3), vec3(1.2)), 0.6);
		sl = mix(sl, lc * mix(0.75, 1.1, t.a), wice);
		lin = mix(lin, sl, snowm);
		g = mix(g, vec3(tn.x, 0.0, -tn.y) * mix(0.7, 0.15, wice), snowm);
		rough = mix(rough, mix(0.75, 0.16, wice), snowm);
		sandy *= 1.0 - snowm;
	}

	// 9. Mép nước: đá cuội tụ từng dải, dải rong và mảnh vụn sóng đánh lên, cát ướt sẫm và bóng.
	float shore = sandy * smoothstep(3.0, 1.2, y) * smoothstep(-3.5, -1.0, y);
	float edge = y - 0.55 + jag * 0.55;                       // > 0: sóng không tới
	if (shore > 0.01) {
		float pw = shore * smoothstep(0.50, 0.66, mid * 0.55 + big * 0.45) * smoothstep(1.7, 0.7, y + jag * 0.6);
		if (pw > 0.01 && k < 0.99) {
			lay(pebble_c, pebble_n, wpos.xz, 0.5, k, vec3(0.223, 0.197, 0.169), t, tn);
			float m = over(pw * 0.95, t.a * 1.3, hgt) * (1.0 - k);
			lin = mix(lin, t.rgb * vec3(0.20, 0.182, 0.155), m);
			g = mix(g, vec3(tn.x, 0.0, -tn.y) * 1.3, m);
			rough = mix(rough, 0.75, m);
		}
		float line = 1.0 - smoothstep(0.0, 0.20, abs(edge - 0.52 - (big - 0.5) * 0.5));
		float weed = line * smoothstep(0.42, 0.62, small * 0.6 + texture(noise_a, wpos.xz * 1.3).r * 0.4) * shore * (1.0 - smoothstep(40.0, 120.0, dist));
		lin = mix(lin, vec3(0.055, 0.042, 0.022), weed * 0.85);
		float line2 = 1.0 - smoothstep(0.0, 0.10, abs(edge - 0.10));
		lin *= 1.0 - line2 * shore * 0.18;
	}
	float wet = sandy * (1.0 - smoothstep(-0.10, 0.28, edge)) * smoothstep(-6.0, -1.0, y);
	float shine = sandy * (1.0 - smoothstep(-0.35, 0.02, edge));
	// Đá sát mép nước cũng sẫm vì ướt, có vệt rong đen.
	float wetrock = (1.0 - sandy) * (1.0 - snowm) * (1.0 - smoothstep(0.3, 1.5, y + jag * 0.8));
	lin *= mix(1.0, 0.46, wet) * mix(1.0, 0.45, wetrock);
	g *= 1.0 - shine * 0.7;

	// Gợn mặt đất cỡ vài mét tới vài chục mét: lưới địa hình thưa (4 - 8 m) nên đồi trơn như nhựa nếu thiếu.
	float landk = smoothstep(0.8, 2.5, y) * (1.0 - snowm * 0.6);
	if (landk > 0.01) {
		vec2 u1 = texture(grass_n, wpos.xz * 0.041).xy * 2.0 - 1.0;
		vec2 u2 = texture(mossrock_n, ROT * wpos.xz * 0.0085).xy * 2.0 - 1.0;
		vec2 u = (u1 * 0.30 + u2 * 0.42) * landk * mix(1.0, 0.45, wdirt);
		g += vec3(u.x, 0.0, -u.y);
	}
	lin *= mix(0.88, 1.07, big) * mix(0.93, 1.05, mid);

	vec3 wn = normalize(normalize(wnrm) + g * mix(1.0, 0.75, k));

	// ---- Dưới nước ----
	float dep = -y;
	if (dep > 0.4) {
		float wk = smoothstep(0.4, 1.8, dep);
		float nk = 1.0 - smoothstep(18.0, 60.0, dist);
		vec3 bg = vec3(0.0);
		// Đáy đảo không có CUSTOM0: vụn và sỏi tự tụ theo nhiễu; đáy khơi thì theo sinh cảnh.
		float patchy = mid * 0.55 + big * 0.45;
		float rub = clamp(bed_k.x + smoothstep(0.54, 0.70, patchy) * 0.55 * smoothstep(1.0, 3.0, dep), 0.0, 1.0);
		float peb = clamp(bed_k.y + smoothstep(0.40, 0.28, patchy) * 0.50, 0.0, 1.0);
		float soil = bed_k.z;
		// Vụn san hô, vỏ sò gãy.
		if (rub > 0.02 && sandy > 0.01) {
			lay(rubble_c, rubble_n, wpos.xz, 0.55, k, vec3(0.30), t, tn);
			float m = over(clamp(rub + jag * 0.5 * rub * (1.0 - rub) * 4.0, 0.0, 1.0), t.a, hgt) * wk * sandy;
			lin = mix(lin, t.rgb * vec3(0.300, 0.262, 0.205) * mix(0.80, 1.12, small), m);
			bg += vec3(tn.x, 0.0, -tn.y) * 1.5 * m;
			hgt = mix(hgt, t.a, m);
			sandy *= 1.0 - m * 0.85;
		}
		if (peb > 0.02 && sandy > 0.01) {
			lay(pebble_c, pebble_n, wpos.xz, 0.45, k, vec3(0.223, 0.197, 0.169), t, tn);
			float m = over(clamp(peb + jag * 0.7 * peb * (1.0 - peb) * 4.0, 0.0, 1.0), t.a * 1.2, hgt) * wk * sandy;
			lin = mix(lin, t.rgb * vec3(0.190, 0.170, 0.140), m);
			bg += vec3(tn.x, 0.0, -tn.y) * 1.5 * m;
			hgt = mix(hgt, t.a, m);
			sandy *= 1.0 - m * 0.9;
		}
		// Bùn lẫn rễ và lá mục dưới thảm cỏ, rừng tảo; nhìn xa thì chính là màu của thảm lá đã thưa bớt.
		float mat_k = clamp(soil * (0.55 + 0.8 * small) * mix(1.0, 1.45, smoothstep(8.0, 34.0, dist)), 0.0, 1.0) * wk;
		lin = mix(lin, vec3(0.040, 0.074, 0.018) * (0.55 + 0.9 * small) * mix(1.0, 1.35, smoothstep(8.0, 34.0, dist)), mat_k);
		// Gân cát: hai cỡ (nông gân nhỏ sát nhau, sâu gân lớn thưa), đọng vụn tối ở rãnh.
		float rk = sandy * wk * nk;
		if (rk > 0.01) {
			float s1 = mix(0.62, 0.26, smoothstep(5.0, 16.0, dep));
			mat2 rr = mat2(vec2(0.94, 0.34), vec2(-0.34, 0.94));
			vec2 rp = rr * wpos.xz + vec2((mid - 0.5) * 0.4, (big - 0.5) * 2.2);
			vec3 rt = texture(ripple, rp * s1).xyz;
			float gone = smoothstep(0.30, 0.52, big * 0.5 + mid * 0.5) * (1.0 - 0.75 * smoothstep(17.0, 34.0, dep));
			vec2 rn = transpose(rr) * (rt.xy - 0.5) * 2.0;
			bg += vec3(rn.x, 0.0, rn.y) * 0.95 * rk * gone;
			lin *= 1.0 + (rt.z - 0.5) * 0.30 * rk * gone;
		}
		// Đá chìm: tảo, tảo san hô hồng, hà phủ loang lổ.
		float rocky = clamp(1.0 - sandy, 0.0, 1.0) * wrock * wk;
		if (rocky > 0.02) {
			vec2 q = up > 0.6 ? wpos.xz : (abs(wnrm.x) > abs(wnrm.z) ? wpos.zy : wpos.xy);
			vec4 gc = texture(grow_c, q * 0.40);
			vec2 gn = texture(grow_n, q * 0.40).xy - 0.5;
			float m = smoothstep(0.30, 0.60, (0.35 + 0.5 * big + 0.4 * (small - 0.5) + (gc.a - hgt) * 0.4) * mix(1.1, 0.45, smoothstep(26.0, 46.0, dep))) * rocky;
			lin = mix(lin, gc.rgb, m * 0.9);
			bg += (up > 0.6 ? vec3(gn.x, 0.0, -gn.y) : vec3(gn.x, gn.y, 0.0)) * 1.8 * m;
			// Cát đọng trên mặt ngửa của đá.
			lin = mix(lin, vec3(0.30, 0.262, 0.195), rocky * smoothstep(0.90, 0.985, up + jag * 0.05) * 0.55);
		}
		wn = normalize(wn + bg);
		lin = sea_light(lin, wpos, wn.y, dist);
	}

	ALBEDO = lin;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ROUGHNESS = mix(mix(rough, 0.55, max(wet * 0.8, wetrock)), 0.16, shine * smoothstep(-1.0, -0.2, y));
	SPECULAR = mix(0.28, 0.5, max(shine, wetrock));
	// Kẽ lõm của ảnh (độ cao thấp) và gầm tán cây nhận ít sáng trời hơn.
	AO = mix(1.0, smoothstep(-0.15, 0.55, hgt), 0.45 * (1.0 - k)) * (1.0 - shade_k * 0.20);
	AO_LIGHT_AFFECT = 0.25;
}

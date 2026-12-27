shader_type spatial;
render_mode diffuse_burley;

// Đá ngầm, vòm, hang, tường đồn, cột đá, gỗ xác tàu (AM3): ảnh nền chiếu ba mặt + lớp bám dưới nước (sea_growth).
// obj = true: ảnh bám theo vật (cột đổ, gỗ xoay) thay vì theo thế giới. Màu đỉnh: R độ hở, G mặt đọng cát, B nhiễu, A = chất liệu phụ.
#include "res://shaders/sea_light.gdshaderinc"
#include "res://shaders/sea_growth.gdshaderinc"

uniform sampler2D base_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;     // màu + độ cao
uniform sampler2D base_n : filter_linear_mipmap_anisotropic, repeat_enable;                   // pháp tuyến xy + nhám
uniform vec3 avg = vec3(0.200, 0.153, 0.119);
uniform vec3 tone = vec3(0.205, 0.186, 0.156);
uniform float keep = 0.5;
uniform float scale = 0.22;
uniform float bump = 1.6;
uniform bool obj = false;
uniform vec3 alt = vec3(0.060, 0.034, 0.022);     // màu chất liệu phụ (sắt gỉ, dây) theo COLOR.a
uniform bool vcol = true;                         // lưới có màu đỉnh AO hay không
uniform vec3 lit = vec3(0.0);                      // ánh đèn dội quanh vách trong hang (chỗ COLOR.a), thay cho ánh trời không lọt vào
uniform float dry = 0.0;                          // trong hang trên mặt nước: ướt lấp loáng, không rêu nắng
uniform float shore = 0.0;                        // khối nhô khỏi mặt biển: viền rong, hà ở mép nước, rêu trên cao

varying vec3 wpos;
varying vec3 wn0;
varying vec3 pp;
varying vec3 pn;
varying vec3 bx;
varying vec3 by;
varying vec3 bz;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	bx = normalize(MODEL_MATRIX[0].xyz);
	by = normalize(MODEL_MATRIX[1].xyz);
	bz = normalize(MODEL_MATRIX[2].xyz);
	wn0 = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float s = length(MODEL_MATRIX[1].xyz);
	pp = obj ? VERTEX * s : wpos;
	pn = obj ? NORMAL : wn0;
}

void fragment() {
	vec3 n0 = normalize(pn);
	vec4 vc = vcol ? COLOR : vec4(1.0, 0.0, 0.5, 0.0);
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float dep = -wpos.y;
	vec3 an = pow(abs(n0), vec3(5.0));
	an /= an.x + an.y + an.z;
	vec4 t = vec4(0.0);
	vec3 g = vec3(0.0);
	float rg = 0.0;
	float ws = 0.0;
	float s2 = scale * 0.23;
	float k = smoothstep(14.0, 60.0, dist) * 0.8 + 0.12;
	if (an.x > 0.10) { t += mix(texture(base_c, pp.zy * scale), texture(base_c, pp.zy * s2 + 0.3), k) * an.x; vec3 n = texture(base_n, pp.zy * scale).xyz; g += vec3(0.0, n.y - 0.5, n.x - 0.5) * an.x; rg += n.z * an.x; ws += an.x; }
	if (an.y > 0.10) { t += mix(texture(base_c, pp.xz * scale), texture(base_c, pp.xz * s2 + 0.3), k) * an.y; vec3 n = texture(base_n, pp.xz * scale).xyz; g += vec3(n.x - 0.5, 0.0, 0.5 - n.y) * an.y; rg += n.z * an.y; ws += an.y; }
	if (an.z > 0.10) { t += mix(texture(base_c, pp.xy * scale), texture(base_c, pp.xy * s2 + 0.3), k) * an.z; vec3 n = texture(base_n, pp.xy * scale).xyz; g += vec3(n.x - 0.5, n.y - 0.5, 0.0) * an.z; rg += n.z * an.z; ws += an.z; }
	t /= ws; g /= ws; rg /= ws;
	g *= 2.0 * bump;
	vec3 c = t.rgb / avg;
	float l = dot(c, vec3(0.3, 0.5, 0.2));
	c = mix(vec3(l), c, keep) * tone;
	c = mix(c, alt * (0.6 + 0.6 * l), vc.a);
	c *= mix(0.86, 1.14, vc.b);
	vec3 wn = normalize(wn0);
	float up = wn.y;
	float rough = mix(0.72, 1.0, rg);
	if (dep > 0.0 && dry < 0.5) {
		grow(c, g, t.a, an, pp, up, vc.r, dep);
	} else if (dep > 0.0) {
		grow(c, g, t.a, an, pp, up, vc.r * 0.5, dep + 12.0);
	}
	if (shore > 0.0 && dep < 0.6) {
		float sm = texture(noise_a, wpos.xz * 0.19 + wpos.y * 0.13).r;
		float md = texture(noise_a, wpos.xz * 0.031 + 0.17).r;
		float inside = vc.a;
		// Trên cạn: rêu mặt ngửa; mép nước: dải hà trắng xám rồi rong đen, đá ướt sẫm.
		float moss = smoothstep(0.35, 0.85, up + (sm - 0.5) * 0.9) * smoothstep(0.42, 0.62, md * 0.6 + sm * 0.4) * smoothstep(1.8, 4.5, wpos.y) * (1.0 - inside);
		c = mix(c, l * vec3(0.060, 0.070, 0.024), moss * 0.7);
		float y = wpos.y + (sm - 0.5) * 0.9;
		float bar = smoothstep(0.1, 0.5, y) * smoothstep(1.5, 0.8, y) * smoothstep(0.42, 0.6, t.a * 0.6 + sm * 0.4);
		c = mix(c, vec3(0.26, 0.245, 0.21) * (0.6 + 0.6 * t.a), bar * 0.45);
		float wet = 1.0 - smoothstep(0.5, 1.7, y);
		c *= mix(1.0, 0.45, wet);
		c = mix(c, vec3(0.030, 0.036, 0.014), smoothstep(0.35, -0.5, y) * 0.55);
		c *= mix(1.0, 0.80, inside);
		rough = mix(rough, 0.35, max(wet, inside * 0.55));
	}
	vec3 gw = obj ? bx * g.x + by * g.y + bz * g.z : g;
	wn = normalize(wn + gw);
	c *= mix(0.32, 1.0, vc.r);
	ALBEDO = dep > 0.0 ? sea_light(c, wpos, wn.y * mix(1.0, 0.1, vc.a * shore), dist) : c;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ROUGHNESS = rough;
	SPECULAR = 0.3;
	AO = mix(0.35, 1.0, vc.r);
	AO_LIGHT_AFFECT = 0.35;
	if (shore > 0.0 && vc.a > 0.01) {
		// Trong lòng đá: không có ánh trời, đèn vẫn soi đủ.
		AO *= 1.0 - 0.95 * vc.a;
		AO_LIGHT_AFFECT = 0.0;
		EMISSION = ALBEDO * lit * vc.a * vc.r * smoothstep(-2.5, 1.0, wpos.y);
	}
}

// San hô, bọt biển, hải quỳ, sao biển... (scripts/sea_kit.gd, lưới tools/sea/coral.py).
// Màu đỉnh: R độ hở, G đầu non, B lệch sắc, A trọng số đung đưa. INSTANCE_CUSTOM: rgb = sắc riêng từng cây (tuyến tính), a = 0..1 ngẫu nhiên.
#include "res://shaders/sea_light.gdshaderinc"

uniform sampler2D van : filter_linear_mipmap_anisotropic, repeat_enable;      // R, G pháp tuyến; B độ cao
uniform float van_s = 4.0;            // số lần lặp trên một mét (chiếu ba mặt) hoặc hệ số UV
uniform float van_k = 1.0;            // độ gồ
uniform float van_dark = 0.55;        // rãnh tối bao nhiêu
uniform vec3 tip = vec3(0.62, 0.56, 0.44);
uniform float tip_k = 0.6;
uniform float amp = 0.0;              // đung đưa (m ở ngọn)
uniform float speed = 1.0;
uniform float back = 0.0;
uniform float glow = 0.0;
uniform float old = 0.5;              // gốc chết phủ tảo
uniform float rough = 0.85;
uniform float far = 0.0;

varying vec3 wpos;
varying vec3 opos;
varying vec3 onrm;
varying flat vec4 tint;
varying float scale_k;

void vertex() {
	tint = INSTANCE_CUSTOM;
	vec3 root = MODEL_MATRIX[3].xyz;
	scale_k = length(MODEL_MATRIX[1].xyz);
	VERTEX *= sea_far(root, CAMERA_POSITION_WORLD, far);
	opos = VERTEX * scale_k;
	onrm = NORMAL;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (amp > 0.0 && COLOR.a > 0.0) {
		vec3 d = sea_sway(root, wpos, COLOR.a, max(wpos.y - root.y, 0.0), amp * scale_k, speed);
		wpos += d;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(wpos, 1.0)).xyz;
	}
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 h3;
#ifdef TRI
	vec3 on = normalize(onrm);
	vec3 an = pow(abs(on), vec3(4.0));
	an /= an.x + an.y + an.z;
	vec3 t1 = texture(van, opos.zy * van_s).xyz;
	vec3 t2 = texture(van, opos.xz * van_s).xyz;
	vec3 t3 = texture(van, opos.xy * van_s).xyz;
	float h = t1.z * an.x + t2.z * an.y + t3.z * an.z;
	vec3 g = vec3(0.0, t1.y - 0.5, t1.x - 0.5) * an.x + vec3(t2.x - 0.5, 0.0, 0.5 - t2.y) * an.y + vec3(t3.x - 0.5, t3.y - 0.5, 0.0) * an.z;
	vec3 bn = normalize(on + g * 2.0 * van_k);
	// Đưa pháp tuyến không gian vật về không gian nhìn theo đúng phép xoay đã có của NORMAL.
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	vec3 ox = dFdx(opos), oy = dFdy(opos);
	vec3 cn = bn - on * dot(bn, on);
	vec3 ov = cross(ox, oy);
	float det = dot(ov, ov);
	if (det > 1e-16) {
		vec3 u = cross(oy, ov) / det;
		vec3 v = cross(ov, ox) / det;
		n = normalize(n + (dx * dot(cn, u) + dy * dot(cn, v)));
	}
#else
	vec3 t = texture(van, UV * van_s).xyz;
	float h = t.z;
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	vec2 ux = dFdx(UV), uy = dFdy(UV);
	vec3 T = dx * uy.y - dy * ux.y;
	vec3 B = dy * ux.x - dx * uy.x;
	float m = max(dot(T, T), dot(B, B));
	if (m > 1e-18) {
		float s = inversesqrt(m);
		n = normalize(n + (T * s * (t.x - 0.5) + B * s * (t.y - 0.5)) * 2.0 * van_k * sign(ux.x * uy.y - ux.y * uy.x));
	}
#endif
	if (!FRONT_FACING) {
		n = -n;
	}
	NORMAL = n;
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float ao = COLOR.r;
	vec3 c = tint.rgb;
	c *= mix(0.80, 1.18, COLOR.b);
	c.r *= mix(0.90, 1.10, fract(tint.a * 7.3 + COLOR.b * 0.5));
	c *= mix(1.0 - van_dark, 1.12, h);
	// Đầu non nhạt màu, gốc già ám tảo.
	c = mix(c, mix(tip, c * 2.2, 0.35), COLOR.g * tip_k);
	float dead = old * (1.0 - smoothstep(0.05, 0.42, opos.y / max(scale_k, 0.2) + (h - 0.5) * 0.2)) * (1.0 - COLOR.g);
	c = mix(c, vec3(0.052, 0.050, 0.026) * (0.6 + 0.8 * h), dead * 0.75);
	c *= mix(0.30, 1.0, ao);
	float up = (INV_VIEW_MATRIX * vec4(n, 0.0)).y;
	ALBEDO = sea_light(c, wpos, up, dist);
	ROUGHNESS = rough;
	SPECULAR = 0.25;
	AO = mix(0.45, 1.0, ao);
	AO_LIGHT_AFFECT = 0.4;
	if (back > 0.0) {
		BACKLIGHT = ALBEDO * back;
	}
	if (glow > 0.0) {
		float nt = 1.0 - smoothstep(0.1, 0.5, sea_sun.w);
		EMISSION = tint.rgb * glow * COLOR.g * (0.55 + 0.45 * sin(TIME * (0.6 + tint.a) + tint.a * 40.0)) * max(nt, smoothstep(24.0, 40.0, -wpos.y));
	}
}

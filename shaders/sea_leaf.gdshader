shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// Lá mỏng dưới nước (AM3): quạt biển, tảo nâu, tảo đỏ (ảnh trong suốt), cỏ biển, tảo bẹ (dải lá có vân nhăn).
// Màu đỉnh như sea_coral. INSTANCE_CUSTOM: rgb = sắc (tuyến tính), a = số ngẫu nhiên 0..1; tảo bẹ: a = độ cao chân đốt / 64 m.
#include "res://shaders/sea_light.gdshaderinc"

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D tex_n : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D van : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool cut = false;             // có ảnh trong suốt
uniform bool tall = false;            // tảo bẹ ghép đốt: đung đưa theo độ cao thật trên gốc
uniform float amp = 0.1;
uniform float speed = 1.0;
uniform float back = 0.5;
uniform vec3 tip = vec3(0.5, 0.42, 0.2);
uniform float tip_k = 0.3;
uniform float glow = 0.0;
uniform float far = 0.0;

varying vec3 wpos;
varying flat vec4 tint;

void vertex() {
	tint = INSTANCE_CUSTOM;
	vec3 root = MODEL_MATRIX[3].xyz;
	float sc = length(MODEL_MATRIX[1].xyz);
	VERTEX *= sea_far(root, CAMERA_POSITION_WORLD, far);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 d;
	if (tall) {
		float h = tint.a * 64.0 + VERTEX.y * sc;
		// Thân: cong theo độ cao, mọi đốt cùng một công thức nên khớp nhau; lá lắc thêm quanh thân.
		float w = h * h / (h + 7.0) * 0.16;
		d = sea_sway(vec3(root.x, 0.0, root.z), wpos, 1.0, h, w * amp, speed);
		d += sea_sway(root + VERTEX * 2.0, wpos, COLOR.a, 1.0, 0.10, speed * 1.7) * step(0.02, COLOR.a);
	} else {
		d = sea_sway(root, wpos, COLOR.a, max(wpos.y - root.y, 0.05), amp * sc, speed);
	}
	wpos += d;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(wpos, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float l = 1.0;
	vec3 t;
	if (cut) {
		vec4 c4 = texture(tex, UV);
		// Lá xa thu nhỏ trong mipmap mất độ phủ: nới ngưỡng để khỏi biến mất.
		float a = c4.a * (1.0 + smoothstep(6.0, 40.0, dist) * 1.6);
		ALPHA = a;
		ALPHA_SCISSOR_THRESHOLD = 0.42;
		ALPHA_ANTIALIASING_EDGE = 0.25;
		ALPHA_TEXTURE_COORDINATE = UV * 2048.0;
		l = c4.r * 1.35;
		t = texture(tex_n, UV).xyz;
	} else {
		t = texture(van, UV * vec2(1.0, 0.55)).xyz;
		l = mix(0.72, 1.16, t.z);
	}
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
	vec2 ux = dFdx(UV), uy = dFdy(UV);
	vec3 T = dx * uy.y - dy * ux.y;
	vec3 B = dy * ux.x - dx * uy.x;
	float m = max(dot(T, T), dot(B, B));
	if (m > 1e-18) {
		n = normalize(n + (T * (t.x - 0.5) - B * (t.y - 0.5)) * inversesqrt(m) * 1.3);
	}
	if (dot(n, VIEW) < 0.0) {
		n = -n;
	}
	NORMAL = n;
	vec3 c = tint.rgb * l * mix(0.72, 1.22, COLOR.b);
	c = mix(c, mix(tip, c * 1.6, 0.4), COLOR.g * tip_k);
	c *= mix(0.28, 1.0, COLOR.r);
	float up = abs((INV_VIEW_MATRIX * vec4(n, 0.0)).y) * 0.6 + 0.4;
	ALBEDO = sea_light(c, wpos, up, dist);
	BACKLIGHT = ALBEDO * back;
	ROUGHNESS = 0.62;
	SPECULAR = 0.3;
	if (glow > 0.0) {
		float nt = 1.0 - smoothstep(0.1, 0.5, sea_sun.w);
		EMISSION = tint.rgb * glow * COLOR.g * max(nt, smoothstep(24.0, 40.0, -wpos.y)) * (0.6 + 0.4 * sin(TIME * 0.8 + tint.a * 40.0));
	}
}

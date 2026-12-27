shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// Dương xỉ, cây lá to dưới tán rừng (lưới quét, assets/nature/cover). Màu đỉnh: r = tối dần về gốc, g = độ mềm.

#include "res://shaders/cover.gdshaderinc"

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float dens = 1.0;
uniform float slot = 0.0;          // mỗi loài một dải ngẫu nhiên + một mảng rừng riêng
varying float occ;
varying flat float hue;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float s = length(MODEL_MATRIX[0].xyz);
	mat3 m = mat3(MODEL_MATRIX) / s;
	vec2 p = root.xz;
	vec4 rnd = INSTANCE_CUSTOM;
	float k = ring_k(distance(p, CAMERA_POSITION_WORLD.xz), rnd.w);
	vec4 g = near4(f_ground, p);
	vec4 ax = near4(f_aux, p);
	float pn = textureLod(noise_a, p * 0.043 + slot * 0.37, 0.0).r;
	float want = smoothstep(0.10, 0.45, ax.r) * smoothstep(0.05, 0.4, g.a) * smoothstep(0.40, 0.60, pn) * dens;
	if (rnd.x > want || k <= 0.01) {
		VERTEX = vec3(0.0);
	} else {
		vec3 n;
		float h = ground_h(p, n);
		vec3 base = vec3(p.x, h - 0.03, p.y);
		vec3 q = VERTEX * s * k;
		vec3 w = m * q;
		vec3 tr = trodden(base);
		vec2 o = gust(p, rnd.y) * 0.35 * (1.0 - tr.z) + tr.xy * 0.6;
		w.xz += o * q.y * (0.4 + COLOR.g);
		w.y *= 1.0 - tr.z * 0.55;
		w.y += -(n.x * w.x + n.z * w.z) / n.y;
		w += base;
		VERTEX = (w - root) * mat3(MODEL_MATRIX) / (s * s);
		occ = COLOR.r;
		hue = rnd.y;
	}
}

void fragment() {
	vec4 t = texture(tex, UV);
	float lv = max(textureQueryLod(tex, UV).y, 0.0);
	ALPHA = t.a * (1.0 + lv * 0.28);
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	vec3 c = t.rgb * mix(vec3(0.78, 0.86, 0.72), vec3(1.18, 1.06, 0.88), hue) * occ;
	ALBEDO = c;
	ROUGHNESS = 0.62;
	SPECULAR = 0.30;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	BACKLIGHT = c * vec3(1.0, 1.15, 0.5) * 0.7;
	AO = occ;
	AO_LIGHT_AFFECT = 0.2;
}

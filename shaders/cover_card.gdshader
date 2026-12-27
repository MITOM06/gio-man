shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// Bụi cỏ, hoa: vài tấm ảnh quét (assets/nature/cover/tham_c.webp, lưới 4 x 4 ô) chụm lại. Loại nào mọc ở đâu do shader chọn.

#include "res://shaders/cover.gdshaderinc"

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float grow = 1.0;          // vòng xa: bụi to hơn để ít bụi vẫn kín đất
uniform float dens = 1.0;

varying flat vec3 tone;
varying flat vec4 cell;            // góc ô (xy), bề rộng ô (z), giữ màu ảnh (w)
varying flat vec3 lum;             // màu trung bình của ô
varying float hk;
varying flat float tuft;           // 1 = khóm đứng riêng trên cát: chân thu tròn lại

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float s = length(MODEL_MATRIX[0].xyz);
	mat3 m = mat3(MODEL_MATRIX) / s;
	vec2 p = root.xz;
	vec4 rnd = INSTANCE_CUSTOM;
	float d = distance(p, CAMERA_POSITION_WORLD.xz);
	float k = ring_k(d, rnd.w);
	vec4 g = near4(f_ground, p);
	vec4 ax = near4(f_aux, p);
	float big = textureLod(noise_a, p * 0.0072, 0.0).r;
	float mid = textureLod(noise_a, p * 0.031 + vec2(0.41, 0.17), 0.0).r;
	float sm = textureLod(noise_a, p * 0.19 + vec2(0.13, 0.71), 0.0).r;
	float den = g.a * (1.0 - ax.r * 0.80) * mix(0.55, 1.25, smoothstep(0.30, 0.65, mid * 0.5 + sm * 0.5)) * dens;
	bool beach = false;
	if (rnd.x > den) {
		// Bãi cát, bờ đất: từng khóm cỏ cao mọc thưa thành đám
		beach = rnd.x < ax.g * smoothstep(0.54, 0.66, sm * 0.6 + mid * 0.4) * 0.8 * dens / (grow * grow);
		if (!beach) {
			k = 0.0;
		}
	}
	if (k <= 0.01) {
		VERTEX = vec3(0.0);
	} else {
		float dry = smoothstep(0.50, 0.82, big * 0.6 + mid * 0.4);
		vec2 sz = vec2(0.80, 0.40);
		cell = vec4(rnd.y < 0.5 ? 0.0 : 0.5, 0.0, 0.5, 0.35);
		lum = rnd.y < 0.5 ? vec3(0.130, 0.124, 0.051) : vec3(0.110, 0.113, 0.040);
		if (rnd.y < dry * 0.75) {
			cell = vec4(0.0, 0.25, 0.5, 0.45);
			lum = vec3(0.106, 0.109, 0.036);
		}
		// Hoa, cây lá nhỏ: từng đám một loài
		float patch_f = textureLod(noise_a, p * 0.052 + vec2(0.77, 0.23), 0.0).r;
		float pf = smoothstep(0.60, 0.72, patch_f) * 0.30 + 0.012;
		if (beach) {
			cell = vec4(0.5, 0.25, 0.5, 0.75);
			lum = vec3(0.188, 0.175, 0.080);
			sz = vec2(0.80, 0.46);
		} else if (rnd.z < pf) {
			float t = fract(textureLod(noise_a, p * 0.0051 + 0.31, 0.0).r * 7.0 + rnd.y * 0.35);
			float i = ax.r > 0.3 ? 4.0 : floor(t * 5.99);                    // dưới tán: tầm ma
			vec2 c = i < 0.5 ? vec2(2.0, 2.0) : (i < 1.5 ? vec2(3.0, 2.0) : vec2(i - 2.0, 3.0));
			cell = vec4(c * 0.25, 0.25, 0.92);
			lum = vec3(0.10, 0.10, 0.03);
			sz = vec2(0.50, 0.50);
		}
		tone = beach ? vec3(0.150, 0.140, 0.066) : meadow(srgb_lin(g.rgb), big, mid);
		vec3 n;
		float h = ground_h(p, n);
		vec3 base = vec3(p.x, h - 0.025, p.y);
		// Nhìn dốc từ trên cao xuống, tấm cỏ lộ thành que, thành chữ thập: hạ dần vào nền (cùng màu).
		float far = distance(base, CAMERA_POSITION_WORLD);
		float steep = smoothstep(0.42, 0.75, (CAMERA_POSITION_WORLD.y - h) / max(far, 0.1));
		k *= 1.0 - steep * (beach ? smoothstep(9.0, 18.0, d) : smoothstep(14.0, 26.0, far));
		// Cỏ thấp dần ở mép đám và ở vòng xa cho lẫn vào nền
		float tall = mix(0.62, 1.15, smoothstep(0.25, 0.7, mid)) * mix(0.6, 1.0, smoothstep(0.1, 0.6, beach ? 1.0 : g.a)) * mix(1.0, 0.72, smoothstep(30.0, 85.0, d));
		vec3 q = vec3(VERTEX.x * sz.x * grow, VERTEX.y * sz.y * mix(1.0, grow, 0.45) * tall, VERTEX.z * sz.x * grow) * s * k;
		vec3 w = m * q;
		vec3 tr = trodden(base);
		vec2 o = gust(p, rnd.y) * (1.0 - tr.z * 0.8) + tr.xy * 1.1;
		float y = q.y;
		w.xz += o * y * (0.35 + y * 1.4);
		w.y -= dot(o, o) * y * 0.30;
		w.y *= 1.0 - tr.z * 0.62;
		// Gốc bám theo mặt dốc
		w.y += (-(n.x * w.x + n.z * w.z) / n.y) * 0.9;
		w += base;
		VERTEX = (w - root) * mat3(MODEL_MATRIX) / (s * s);
		hk = 1.0 - UV.y;
		tuft = beach ? 1.0 : 0.0;
		vec3 wn = normalize(n + m * NORMAL * 0.28 + vec3(o.x, 0.0, o.y) * 0.25);
		NORMAL = wn * mat3(MODEL_MATRIX) / s;
	}
}

void fragment() {
	vec2 uv = cell.xy + vec2(clamp(UV.x, 0.004, 0.996) * cell.z, clamp(UV.y, 0.004, 0.996) * 0.25);
	vec4 t = texture(tex, uv);
	float lv = max(textureQueryLod(tex, uv).y, 0.0);
	float bowl = 0.55 * pow(abs(UV.x * 2.0 - 1.0), 2.2);
	ALPHA = t.a * (1.0 + lv * 0.34) * mix(1.0, smoothstep(bowl - 0.10, bowl + 0.02, hk), tuft);
	ALPHA_SCISSOR_THRESHOLD = 0.40;
	// Sắc lấy theo thảm cỏ ở mặt đất, ảnh chỉ góp khác biệt giữa các lá; hoa giữ màu thật.
	float l = dot(t.rgb, vec3(0.3, 0.5, 0.2));
	vec3 flat_c = tone * l / dot(lum, vec3(0.3, 0.5, 0.2));
	vec3 own = t.rgb / lum * tone;
	vec3 c = mix(flat_c, mix(own, t.rgb * 0.95, smoothstep(0.7, 0.9, cell.w)), max(cell.w, 0.5));
	c = mix(tone, c, smoothstep(0.0, 0.30, hk) * 0.75 + 0.25);
	c *= mix(0.50, 0.90, smoothstep(0.0, 0.75, hk));
	ALBEDO = c;
	ROUGHNESS = 0.82;
	SPECULAR = 0.22;
	// Hai mặt lá nhận sáng như nhau
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	BACKLIGHT = c * vec3(0.95, 1.10, 0.40) * 0.45 * hk;
	AO = mix(0.45, 1.0, smoothstep(0.0, 0.6, hk));
	AO_LIGHT_AFFECT = 0.2;
}

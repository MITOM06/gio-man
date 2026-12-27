shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// Thân tàu: ván thật chụp ảnh, thớ chạy dọc theo đường cong boong, khe trám hắc ín, đinh sắt chảy gỉ, sơn dầu tróc,
// vệt nước từ lỗ thoát, muối trắng khô, rêu và hà ở mớn nước. Toạ độ y của mesh: 0 là mớn nước.
// UV2 = (dọc thân theo m, cao độ đã trừ độ cong boong) để ván không cắt ngang đường cong mạn.
// COLOR.a = 1: mặt sơn, 0: gỗ quét dầu / hắc ín.

#include "res://shaders/ship_wood.gdshaderinc"

uniform float plank_w = 0.27;
uniform float age : hint_range(0.0, 1.0) = 0.35;      // 0 = vừa ra xưởng, 1 = tàu cướp biển lâu năm

instance uniform vec4 inner = vec4(0.44, 0.33, 0.21, 1.0);      // mặt trong mạn (alpha 12/16 = gỗ trần)

varying vec3 lpos;

void vertex() {
	lpos = VERTEX;
}

void fragment() {
	vec3 n = two_sided(normalize(NORMAL), VERTEX);
	float px = max(length(fwidth(UV2)), 1e-5);
	Board b = plank(UV2, plank_w, 6.2, 0.006, fwidth(UV2.x), fwidth(UV2.y));
	float near = 1.0 - smoothstep(0.012, 0.05, px);

	float n1 = texture(noise, vec2(lpos.z * 0.035, lpos.y * 0.11)).r;
	float n2 = texture(noise, vec2(lpos.z * 0.23, lpos.y * 0.31)).r;
	float drip = texture(noise, vec2(lpos.z * 0.62, lpos.y * 0.028 + 0.3)).r;
	vec3 mk = texture(masks, UV2 * vec2(0.36, 0.42) + vec2(0.0, b.rnd * 0.6)).rgb;

	vec3 base = COLOR.rgb;
	float paint = COLOR.a;
	if (!FRONT_FACING) {
		base = inner.rgb;
		paint = step(abs(inner.a - 0.625), 0.02);
	}
	float lum = dot(base, vec3(0.30, 0.59, 0.11));

	// Gỗ trần: dầu và hắc ín thấm không đều, mỗi tấm một sắc, chỗ phơi nắng bạc đi.
	vec3 wood = base * mix(vec3(1.0), b.col, 0.95) * (0.80 + 0.36 * b.rnd);
	float bleach = smoothstep(0.46, 0.78, n1 + (b.rnd - 0.5) * 0.35) * (0.25 + 0.5 * age);
	wood = mix(wood, vec3(0.42, 0.39, 0.35) * b.col, bleach * 0.38);
	// Sơn dầu: còn thấy thớ bên dưới, phai, tróc lộ gỗ cũ.
	vec3 coat = mix(base, vec3(lum), 0.12 + 0.22 * age) * (0.90 + 0.14 * b.rnd) * mix(vec3(1.0), b.col, 0.30);
	coat *= 0.90 + 0.22 * n2;
	float wear = mk.r + b.seam * 0.35 + (n1 - 0.5) * 0.9 + (1.0 - smoothstep(0.2, 1.8, lpos.y)) * 0.18;
	float peel = smoothstep(1.02 - age * 0.62, 1.16 - age * 0.55, wear);
	vec3 bare = vec3(0.34, 0.29, 0.235) * b.col * (0.75 + 0.5 * b.rnd) * (0.52 + 0.48 * smoothstep(0.08, 0.40, lum));
	coat = mix(coat, bare, peel);
	vec3 c = mix(wood, coat, paint);

	// Mỗi tấm hứng sáng mép trên, tối mép dưới; khe trám hắc ín.
	c *= 1.0 + b.lip * 0.13;
	c = mix(c, vec3(0.045, 0.038, 0.032), b.seam * 0.88);

	// Đinh sắt hai đầu mỗi tấm và ở sườn (cách 1,55 m), gỉ chảy xuống dưới.
	float rib = abs(fract(UV2.x / 1.55) - 0.5) * 1.55;
	float fv = fract(UV2.y / plank_w);
	vec2 nd = vec2(0.775 - rib, (abs(fv - 0.5) - 0.27) * plank_w);
	float nail = (1.0 - smoothstep(0.008, 0.013, length(nd))) * near;
	float rust_run = (1.0 - smoothstep(0.004, 0.03, abs(nd.x))) * smoothstep(0.42, 0.72, texture(noise, vec2(UV2.x * 2.3, UV2.y * 0.07)).r);
	c = mix(c, vec3(0.17, 0.075, 0.035), rust_run * (0.10 + 0.38 * age) * (1.0 - smoothstep(0.03, 0.09, px)));
	c = mix(c, vec3(0.075, 0.05, 0.04), nail);

	// Vệt nước bẩn chảy từ mép boong, muối khô phía trên mớn nước.
	float run = smoothstep(0.54, 0.80, drip) * smoothstep(0.1, 1.4, lpos.y);
	c *= 1.0 - run * (0.16 + 0.30 * age);
	float salt = smoothstep(0.50, 0.74, n2 * 0.55 + drip * 0.5) * smoothstep(0.35, 0.8, lpos.y) * (1.0 - smoothstep(0.9, 2.6, lpos.y));
	c = mix(c, vec3(0.62, 0.60, 0.55), salt * 0.26);

	// Mớn nước: gỗ ướt sẫm, dải rêu, hà bám từng đám bên dưới.
	float edge = lpos.y + (n2 - 0.5) * 0.75;
	float wet = 1.0 - smoothstep(0.25, 0.95, edge);
	float weed = (1.0 - smoothstep(0.02, 0.42, edge)) * (0.45 + 0.55 * smoothstep(0.35, 0.6, n1));
	c *= 1.0 - wet * 0.42;
	vec3 green = mix(vec3(0.115, 0.15, 0.06), vec3(0.19, 0.18, 0.09), n2) * (0.55 + 0.9 * b.col.g * 0.5);
	c = mix(c, green, weed * (0.55 + 0.3 * age));
	float shell = texture(masks, lpos.zy * 0.80).b * smoothstep(0.30 - 0.16 * age, 0.62, n1 + 0.10) * (1.0 - smoothstep(-0.25, 0.18, edge));
	c = mix(c, mix(vec3(0.16, 0.15, 0.12), vec3(0.60, 0.57, 0.49), shell), smoothstep(0.02, 0.25, shell) * 0.85);

	ALBEDO = pow(max(c, vec3(0.0)), vec3(2.2));
	float dry = mix(0.80, 0.56 + 0.18 * n2, paint * (1.0 - peel));
	ROUGHNESS = mix(mix(dry, 0.95, b.seam), 0.22 + 0.35 * weed, wet * (1.0 - 0.6 * shell));
	SPECULAR = 0.42;
	n = bump(n, VERTEX, UV2, b.nrm, mix(1.15, 0.55, paint * (1.0 - peel)) * (1.0 - 0.6 * weed));
	if (shell > 0.02 && near > 0.0) {
		// Vỏ hà nổi khối: nghiêng pháp tuyến theo độ cao trong ảnh.
		vec3 g = vec3(dFdx(shell), dFdy(shell), 0.0);
		vec3 dpx = dFdx(VERTEX);
		vec3 dpy = dFdy(VERTEX);
		vec3 gr = g.x * dpx / max(dot(dpx, dpx), 1e-9) + g.y * dpy / max(dot(dpy, dpy), 1e-9);
		n = normalize(n - gr * 0.022 * near);
	}
	NORMAL = n;
	AO = 1.0 - 0.55 * b.seam;
	AO_LIGHT_AFFECT = 0.4;
}

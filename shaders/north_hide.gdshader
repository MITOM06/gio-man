shader_type spatial;
render_mode cull_disabled;

// Da thú khâu mảng: vách lều và vỏ thuyền da của bộ tộc phương bắc (scripts/north_kit.gd).
// UV = mét (x quanh lều, y dọc vách); UV2.x = số mảng quanh một vòng (0 = không cuộn vòng); UV2.y = độ cao 0..1;
// COLOR.r = ám khói (đỉnh lều), COLOR.g = bám tuyết, COLOR.b = độ căng quanh khung (sáng hơn chỗ gồ).

uniform vec3 hide_a : source_color = vec3(0.55, 0.41, 0.28);
uniform vec3 hide_b : source_color = vec3(0.70, 0.58, 0.43);
uniform vec3 hide_c : source_color = vec3(0.42, 0.35, 0.30);
uniform vec2 panel = vec2(1.25, 1.05);      // cỡ một mảng da (m)
uniform float gloss = 0.0;                  // vỏ thuyền tẩm dầu: bóng hơn
instance uniform float seed = 0.0;
instance uniform float glow = 0.0;          // lửa trong lều hắt qua da (đêm)

varying vec3 wpos;
varying vec3 wnrm;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	// Mép mảng uốn lượn, mỗi hàng lệch nhau như da khâu chồng.
	vec2 q = UV;
	q.y += (vnoise(UV * 1.7 + seed) - 0.5) * 0.30;
	q.x += (vnoise(UV.yx * 1.9 + seed + 9.0) - 0.5) * 0.22;
	float row = floor(q.y / panel.y);
	float px = q.x / panel.x + hash(vec2(row, seed)) * 0.9;
	float col = floor(px);
	if (UV2.x > 0.5) {
		col = mod(col, UV2.x);
	}
	vec2 f = vec2(fract(px) * panel.x, fract(q.y / panel.y) * panel.y);
	float dx = min(f.x, panel.x - f.x);
	float dy = min(f.y, panel.y - f.y);
	float d = min(dx, dy);
	float along = dx < dy ? f.y : f.x;
	float id = hash(vec2(col + seed * 3.1, row + 5.0));
	float id2 = hash(vec2(row + 17.0, col + seed));
	vec3 c = id < 0.42 ? mix(hide_a, hide_b, id2) : (id < 0.78 ? mix(hide_b, hide_a, id2 * 0.5) : mix(hide_c, hide_a, id2 * 0.6));
	float blot = vnoise(UV * 2.6 + id * 40.0) * 0.6 + vnoise(UV * 9.0 + id * 13.0) * 0.4;
	float hair = vnoise(UV * vec2(150.0, 26.0) + id * 7.0);
	c *= 0.74 + 0.36 * blot + 0.16 * (hair - 0.5);
	// Viền mảng sẫm dần, đường nối và mũi khâu.
	c *= 0.86 + 0.14 * smoothstep(0.0, 0.16, d);
	float seam = 1.0 - smoothstep(0.006, 0.018, d);
	float px_w = fwidth(UV.x) + fwidth(UV.y);
	float near = 1.0 - smoothstep(0.010, 0.035, px_w);
	float st = step(fract(along / 0.075), 0.32) * (1.0 - smoothstep(0.026, 0.034, d)) * near;
	c = mix(c, c * 0.38, seam * 0.8);
	c = mix(c, vec3(0.62, 0.54, 0.42), st * 0.55);
	// Khung cọc tì bên trong làm da bạc màu; khói ám đen quanh lỗ thoát khói.
	c *= 0.92 + 0.20 * COLOR.b;
	c = mix(c, vec3(0.07, 0.06, 0.055), COLOR.r * (0.6 + 0.4 * blot));
	float up = normalize(wnrm).y;
	bool front = FRONT_FACING;
	float sn = COLOR.g * smoothstep(0.42, 0.75, vnoise(wpos.xz * 3.1 + wpos.y * 2.0) * 0.55 + COLOR.g * 0.6 + max(up, 0.0) * 0.25);
	if (!front) {
		sn = 0.0;
		c = mix(c, vec3(dot(c, vec3(0.333))) * vec3(1.12, 0.98, 0.80), 0.35) * 0.95;
	}
	vec3 day = mix(c, vec3(0.82, 0.86, 0.92), sn);
	ALBEDO = day;
	// Gồ ghề nhẹ: đường khâu lõm, da nhăn.
	float h = blot * 0.010 + smoothstep(0.0, 0.03, d) * 0.006;
	vec3 dpx = dFdx(VERTEX);
	vec3 dpy = dFdy(VERTEX);
	vec3 r1 = cross(dpy, NORMAL);
	vec3 r2 = cross(NORMAL, dpx);
	float det = dot(dpx, r1);
	vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * NORMAL - g * near);
	ROUGHNESS = mix(0.93, 0.42, gloss * (1.0 - sn));
	SPECULAR = mix(0.18, 0.5, gloss);
	// Đêm: lửa bên trong hắt vàng qua lớp da, chỗ nối dày nên tối, sáng nhất ngang tầm bếp.
	float gl = glow * (0.45 + 0.55 * blot) * (1.0 - 0.75 * seam) * (1.0 - 0.5 * sn) * exp(-pow((UV2.y - 0.28) * 2.3, 2.0));
	EMISSION = vec3(1.0, 0.46, 0.14) * c * gl * 2.6;
	BACKLIGHT = vec3(0.10, 0.07, 0.04);
}

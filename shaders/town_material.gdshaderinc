// Vật liệu nhà cửa, công trình, đồ vật trên bờ từ ảnh quét CC0 (AJ3), dùng qua GeoKit.mat() và HouseSkin.
// Ảnh gói bởi tools/town/pack.py: c_tex = màu + độ cao (hoặc mặt nạ lớp sơn), n_tex = pháp tuyến x, y + độ nhám.
//
// UV2.x: 1 = UV tính theo mét x 0,5 với v hướng LÊN (hộp, dầm, ống GeoKit; vỏ nhà HouseSkin); 2 = như 1 nhưng thớ gỗ
//        chạy theo v (cạnh dài của khối). 0 = không có UV mét: phủ ba mặt theo toạ độ thế giới (hoặc uv_m của model).
// UV2.y: hàng bảng màu + số riêng của căn nhà (phần lẻ); lẻ 0 = lấy số riêng theo chỗ đứng của khối.
// COLOR: r = cao trên nền nhà (0..1 = 0..12 m), g = ngay dưới mái hiên / bậu cửa (nước chảy vệt), b = hốc khuất. Trắng = không biết.
//
// Vết bẩn, bạc màu, rêu tính theo toạ độ thế giới + số riêng từng nhà nên hai nhà cạnh nhau không giống nhau.
// Tiếp tuyến tính bằng đạo hàm màn hình: mesh không cần mang TANGENT.

uniform sampler2D c_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D n_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_a : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float gain = 1.0;              // bù sáng của ảnh đã đưa về xám
uniform float tile_m = 2.0;            // một ô ảnh phủ bao nhiêu mét
uniform float normal_depth = 1.0;
uniform float rough_add = 0.0;
uniform float macro_amount = 0.2;      // loang sáng tối theo mảng lớn
uniform float uv_m = 0.0;              // > 0: dùng UV có sẵn của model, uv_m mét cho 1 đơn vị UV
uniform float grain = 0.0;             // 1 = gỗ: thớ chạy theo cạnh dài của khối
uniform float paint = 0.0;             // 1 = c_tex có lớp sơn (A): chỗ còn sơn nhân màu, chỗ bong giữ màu gỗ
uniform float untile = 0.0;            // 1 = trộn hai bản lệch nhau cho hết lặp ô (tường đá, mặt đường)
uniform float moss = 0.35;             // rêu ở chân tường, chỗ ẩm
uniform float roof = 0.0;              // 1 = mái: sẫm nhạt từng viên, địa y, vệt nước theo dốc
uniform float use_pal = 0.0;           // 1 = màu lấy từ bảng `pal` theo hàng (UV2.y) và số riêng của nhà
uniform vec3 pal[48] : source_color;   // 6 hàng x 8 màu
uniform vec3 snow_at = vec3(-5200.0, -12300.0, 430.0);      // cảng tuyết (small_isles.gd gio_tuyet): x, z, bán kính
#ifdef PLASTER
uniform sampler2D crack_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D crack_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D peel_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D peel_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D under_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D under_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float age = 1.0;               // 0 = vôi mới quét, 1 = cũ
#endif

varying vec3 wpos;
varying vec3 wnrm;
varying flat float mode;
varying flat float seed;
varying flat float row;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	mode = UV2.x;
	row = floor(UV2.y + 0.001);
	seed = UV2.y - row;
	if (seed < 0.002) {
		vec2 o = floor(MODEL_MATRIX[3].xz * 0.5);
		seed = fract(sin(dot(o, vec2(12.9898, 78.233))) * 437.5453);
	}
}

struct Srf {
	bool flat_uv;
	vec2 p, px, py;       // toạ độ ảnh (mét, y hướng xuống) và đạo hàm
	vec3 t, b;            // hướng ngang và hướng lên của ảnh trong thế giới
	vec3 q, qx, qy, w;    // phủ ba mặt
};

// Một lần dán ảnh: màu, độ dốc bề mặt trong thế giới (g), độ nhám.
void tap(in Srf f, sampler2D ct, sampler2D nt, float s, vec2 off, out vec4 c, out vec3 g, out float r) {
	if (f.flat_uv) {
		c = textureGrad(ct, f.p * s + off, f.px * s, f.py * s);
		vec3 n = textureGrad(nt, f.p * s + off, f.px * s, f.py * s).xyz;
		n.xy = n.xy * 2.0 - 1.0;
		g = f.t * n.x + f.b * n.y;
		r = n.z;
		return;
	}
	c = vec4(0.0);
	g = vec3(0.0);
	r = 0.0;
	if (f.w.x > 0.02) {
		vec2 u = vec2(f.q.z, -f.q.y) * s + off;
		vec2 gx = vec2(f.qx.z, -f.qx.y) * s;
		vec2 gy = vec2(f.qy.z, -f.qy.y) * s;
		c += textureGrad(ct, u, gx, gy) * f.w.x;
		vec3 n = textureGrad(nt, u, gx, gy).xyz;
		g += vec3(0.0, n.y * 2.0 - 1.0, n.x * 2.0 - 1.0) * f.w.x;
		r += n.z * f.w.x;
	}
	if (f.w.y > 0.02) {
		vec2 u = f.q.xz * s + off;
		c += textureGrad(ct, u, f.qx.xz * s, f.qy.xz * s) * f.w.y;
		vec3 n = textureGrad(nt, u, f.qx.xz * s, f.qy.xz * s).xyz;
		g += vec3(n.x * 2.0 - 1.0, 0.0, 1.0 - n.y * 2.0) * f.w.y;
		r += n.z * f.w.y;
	}
	if (f.w.z > 0.02) {
		vec2 u = vec2(f.q.x, -f.q.y) * s + off;
		vec2 gx = vec2(f.qx.x, -f.qx.y) * s;
		vec2 gy = vec2(f.qy.x, -f.qy.y) * s;
		c += textureGrad(ct, u, gx, gy) * f.w.z;
		vec3 n = textureGrad(nt, u, gx, gy).xyz;
		g += vec3(n.x * 2.0 - 1.0, n.y * 2.0 - 1.0, 0.0) * f.w.z;
		r += n.z * f.w.z;
	}
}

float ns(vec2 p) {
	return texture(noise_a, p).r;
}

void fragment() {
	vec3 N = normalize(wnrm);
	N = FRONT_FACING ? N : -N;
	vec3 dx = dFdx(wpos);
	vec3 dy = dFdy(wpos);
	float dist = length(wpos - CAMERA_POSITION_WORLD);

	// ---- Khung dán ảnh ----
	Srf f;
	f.flat_uv = mode > 0.5 || uv_m > 0.0;
	if (f.flat_uv) {
		f.p = UV * (mode > 0.5 ? vec2(2.0, -2.0) : vec2(uv_m));
		if (grain > 0.5 && mode > 1.5) {
			f.p = vec2(-f.p.y, f.p.x);
		}
		f.px = dFdx(f.p);
		f.py = dFdy(f.p);
		vec3 a1 = cross(dy, N);
		vec3 a2 = cross(N, dx);
		float sg = sign(dot(dx, a1));
		f.t = (a1 * f.px.x + a2 * f.py.x) * sg;
		f.b = -(a1 * f.px.y + a2 * f.py.y) * sg;
		float k = inversesqrt(max(max(dot(f.t, f.t), dot(f.b, f.b)), 1e-20));
		f.t *= k;
		f.b *= k;
		// Mỗi căn nhà / khối lấy một chỗ khác trên ảnh.
		f.p += vec2(floor(seed * 37.0) * 0.731, floor(seed * 53.0) * 0.419) * tile_m;
	} else {
		f.q = wpos;
		f.qx = dx;
		f.qy = dy;
		f.w = pow(abs(N), vec3(6.0));
		f.w /= max(f.w.x + f.w.y + f.w.z, 1e-4);
	}

	// ---- Nhiễu theo toạ độ thế giới: a = chạy ngang dọc theo tường, y = cao ----
	vec2 hd = N.xz / max(length(N.xz), 1e-3);
	vec2 e = abs(N.y) > 0.9 ? wpos.xz : vec2(dot(wpos.xz, vec2(hd.y, -hd.x)), wpos.y);
	float big = ns(e * 0.060 + seed * 7.3);
	float mid = ns(e * 0.23 + seed * 3.1);
	float fine = ns(e * 0.83 + seed * 5.7);
	float foot = COLOR.r * 12.0;            // cao trên nền nhà, mét (12 = không biết)

	// ---- Dán ảnh ----
	vec4 c;
	vec3 g;
	float rough;
	tap(f, c_tex, n_tex, 1.0 / tile_m, vec2(0.0), c, g, rough);
	if (untile > 0.5) {
		vec4 c2;
		vec3 g2;
		float r2;
		tap(f, c_tex, n_tex, 1.0 / tile_m, vec2(0.37, 0.53), c2, g2, r2);
		float m = smoothstep(0.42, 0.58, ns(e * 0.17 + 0.31) + (c2.a - c.a) * 0.35);
		c = mix(c, c2, m);
		g = mix(g, g2, m);
		rough = mix(rough, r2, m);
	}
	vec3 body = tint;
#ifdef PLASTER
	body *= gain;
#endif
	if (use_pal > 0.5) {
		int i = int(mod(row, 6.0)) * 8 + int(floor(fract(seed * 13.0) * 8.0));
		body *= pal[i] * mix(0.90, 1.08, fract(seed * 31.0));
	}
	vec3 col;
#ifdef PLASTER
	// Vôi trát: nền phẳng; từng mảng rạn, rồi từng mảng bong; chỗ nặng nhất lộ đá / gạch xây bên trong.
	float worn = age * (smoothstep(2.4, 0.0, foot + (mid - 0.5) * 2.2) * 0.13 + (COLOR.g < 0.99 ? COLOR.g * 0.05 : 0.0) + (fract(seed * 17.0) - 0.45) * 0.10);
	float n1 = big * 0.55 + mid * 0.45;
	float n2 = ns(e * 0.11 + seed * 11.9 + 0.4) * 0.6 + fine * 0.18 + mid * 0.22;
	float kc = smoothstep(0.50, 0.58, n1 + worn * 0.5 - (1.0 - age) * 0.08) * min(age * 3.0, 1.0);
	float kp = smoothstep(0.565, 0.625, n2 + worn - 0.018 - (1.0 - age) * 0.14) * min(age * 3.0, 1.0);
	float far_k = smoothstep(45.0, 90.0, dist);
	col = c.rgb * 2.0 * body;
	vec3 bare = vec3(0.34, 0.31, 0.27);
	if (kc > 0.01 && far_k < 0.99) {
		vec4 c1;
		vec3 g1;
		float r1;
		tap(f, crack_c, crack_n, 1.0 / 1.9, vec2(0.0), c1, g1, r1);
		vec3 k1 = mix(c1.rgb * mix(vec3(1.0), body, 0.35) * 1.15, c1.rgb * 2.0 * body, c1.a);
		float kk = kc * (1.0 - far_k);
		col = mix(col, k1, kk);
		g = mix(g, g1 * 1.2, kk);
		rough = mix(rough, r1, kk);
	}
	if (kp > 0.01) {
		vec4 c3;
		vec3 g3;
		float r3;
		tap(f, peel_c, peel_n, 1.0 / 1.7, vec2(0.0), c3, g3, r3);
		// Mép mảng bong ăn theo hình vết bong trong ảnh.
		float on = clamp(1.0 - (1.0 - c3.a) * smoothstep(0.0, 0.55, kp), 0.0, 1.0);
		vec3 k3 = mix(c3.rgb * bare * 2.6, c3.rgb * 2.0 * body, on);
		float deep = smoothstep(0.660, 0.690, n2 + worn + (c3.a - 0.5) * -0.05);
		if (deep > 0.01) {
			vec4 c4;
			vec3 g4;
			float r4;
			tap(f, under_c, under_n, 1.0 / 1.5, vec2(0.0), c4, g4, r4);
			float rim = smoothstep(0.0, 0.5, deep) * (1.0 - smoothstep(0.5, 1.0, deep));
			k3 = mix(k3, c4.rgb * 0.95, deep) * (1.0 - rim * 0.45);
			g3 = mix(g3, g4, deep);
			r3 = mix(r3, r4, deep);
		}
		col = mix(col, k3, smoothstep(0.0, 0.35, kp));
		g = mix(g, g3 * 1.1, kp);
		rough = mix(rough, r3, kp);
	}
#else
	if (paint > 0.5) {
		col = mix(c.rgb * 0.8, c.rgb * 2.0 * body, c.a);
	} else {
		col = c.rgb * gain * body;
	}
#endif

	// ---- Loang, bạc màu ----
	col *= mix(1.0 - macro_amount, 1.0 + macro_amount * 0.7, big * 0.6 + mid * 0.4) * mix(0.95, 1.05, fine);
	if (grain > 0.5) {
		// Gỗ phơi nắng mưa: bạc xám, mỗi khối một khác.
		float grey = smoothstep(0.35, 0.75, mid) * 0.45;
		float l = dot(col, vec3(0.3, 0.6, 0.1));
		col = mix(col, vec3(l) * vec3(1.04, 1.0, 0.94), grey * (1.0 - paint * 0.7));
	}
	if (roof > 0.5) {
		// Từng viên một sắc: nhiễu cỡ viên ngói; địa y xám, rêu ở mép dưới, muội quanh nóc.
		vec2 rp = f.flat_uv ? f.p : wpos.xz;
		float one = ns(rp * vec2(0.71, 0.37) + seed) * 0.6 + ns(rp.yx * 0.93 + 0.2) * 0.4;
		col *= mix(vec3(0.62, 0.60, 0.62), vec3(1.30, 1.24, 1.16), smoothstep(0.28, 0.72, one));
		float l = dot(col, vec3(0.3, 0.6, 0.1));
		col = mix(col, vec3(l) * vec3(1.12, 1.0, 0.84), fract(seed * 23.0) * 0.5);
		float lich = smoothstep(0.60, 0.72, ns(rp * 0.21 + seed * 9.0) * 0.6 + fine * 0.4);
		col = mix(col, vec3(0.36, 0.35, 0.28) * (0.6 + l * 1.4), lich * 0.55);
		float streak = ns(vec2(rp.x * 0.55, rp.y * 0.05) + seed);
		col *= 1.0 - 0.35 * smoothstep(0.52, 0.70, streak);
	}
	// Vệt nước chảy dưới hiên, dưới bậu cửa; bùn hắt và rêu ở chân tường.
	if (abs(N.y) < 0.6) {
		float st = ns(vec2(e.x * 0.62, e.y * 0.045) + seed * 2.3) * 0.65 + ns(vec2(e.x * 1.9, e.y * 0.11)) * 0.35;
		float under = COLOR.g < 0.99 ? COLOR.g : 0.0;
		col *= 1.0 - (0.10 + 0.55 * under) * smoothstep(0.46, 0.68, st);
		float splash = smoothstep(0.95, 0.0, foot + (fine - 0.5) * 0.9 + (mid - 0.5) * 0.6);
		col = mix(col, col * vec3(0.55, 0.47, 0.37) + vec3(0.012, 0.009, 0.006), splash * 0.75);
		float wet = smoothstep(1.3, 0.1, foot + (mid - 0.5) * 1.6) * smoothstep(0.50, 0.66, big * 0.5 + fine * 0.5) * moss;
		col = mix(col, vec3(0.085, 0.105, 0.045) * (0.6 + c.a * 0.8), wet);
	} else if (N.y > 0.6 && roof < 0.5) {
		col = mix(col, col * vec3(0.86, 0.84, 0.80), smoothstep(0.45, 0.7, mid) * 0.5);
	}
	if (COLOR.b < 0.99) {
		col *= 1.0 - 0.45 * COLOR.b;
	}

	// Tuyết trên mái, bậu cửa, đồ vật ở cảng tuyết: dày ở phần nằm, gió thổi trơ từng vạt.
	if (N.y > 0.25 && distance(wpos.xz, snow_at.xy) < snow_at.z) {
		float lie = smoothstep(0.30, 0.62, N.y + (big - 0.5) * 0.9 + (mid - 0.5) * 0.5 + (c.a - 0.5) * 0.12);
		col = mix(col, vec3(0.72, 0.77, 0.84) * (0.92 + 0.14 * fine), lie);
		g *= 1.0 - 0.75 * lie;
		rough = mix(rough, 0.8, lie);
	}

	g -= N * dot(g, N);
	vec3 wn = normalize(N + g * normal_depth * mix(1.0, 0.55, smoothstep(30.0, 120.0, dist)));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ALBEDO = clamp(col, vec3(0.0), vec3(0.92));
	ROUGHNESS = clamp(rough + rough_add, 0.08, 1.0);
	METALLIC = 0.0;
	SPECULAR = 0.35;
}

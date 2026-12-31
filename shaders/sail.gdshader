shader_type spatial;
// Buồm không nhận bóng: tấm vải phồng tự đổ bóng lên chính nó thành vệt cong đậm trên mọi cánh.
render_mode cull_disabled, shadows_disabled, diffuse_lambert_wrap;
// Buồm vải bố: khổ vải 60 cm may dọc, băng cuốn có hàng dây bốc, dây viền mép, vá, ố nước mưa và khói, nắng xuyên qua.
// UV = 0..1 trên cánh buồm, UV2 = mét. COLOR.r = mức rung của đỉnh (0 = buộc vào xà), COLOR.g = độ sâu túi gió.
// CUSTOM0 = độ phồng, CUSTOM1 = chỗ đỉnh dồn về khi cuốn (buồm dọc; w = 1 nếu có).

uniform vec3 tint : source_color = vec3(0.93, 0.90, 0.80);
uniform sampler2D cloth_a : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cloth_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float age : hint_range(0.0, 1.0) = 0.35;
uniform float flutter = 0.10;
// Buồm sọc (trang trí của người chơi): stripes = số cặp sọc mỗi cánh, 0 = một màu.
uniform vec3 tint2 : source_color = vec3(0.93, 0.90, 0.80);
uniform float stripes = 0.0;
// Buồm rách (scripts/ship_damage.gd đặt riêng từng tấm): x = mức rách 0..1, y = hạt giống để mỗi tấm thủng một kiểu.
instance uniform vec2 tear = vec2(0.0, 0.0);
// Gió trong buồm: 1 = no gió đúng hình dựng; nhỏ hơn thì xẹp bớt, lớn hơn thì căng phồng thêm (Ship._update_sails).
instance uniform float fill = 1.0;
// Buồm dọc: 0 = căng, 1 = cuốn gọn sát cột / xà / dây.
instance uniform float furl = 0.0;
varying float FURL;
varying float BELLY;


float tear_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float tear_noise(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(tear_hash(vec2(i, 9.0)), tear_hash(vec2(i + 1.0, 9.0)), f * f * (3.0 - 2.0 * f));
}

// Khổ vải ở chỗ u còn dài từ xà tới đâu (0..1 theo UV.y). Hai mép buồm có dây viền nên giữ được.
float torn_keep(float u, float mx, vec2 t) {
	float n = tear_noise(u * 3.4 + t.y) * 0.72 + tear_noise(u * 8.0 + t.y * 1.7) * 0.28;
	float deep = smoothstep(0.98 - 0.72 * t.x, 1.30 - 0.72 * t.x, n) * smoothstep(0.03, 0.11, u) * smoothstep(0.03, 0.11, 1.0 - u);
	if (deep <= 0.0) {
		return 1.0;
	}
	float bolt = mx / 0.60;
	float strip = tear_hash(vec2(floor(bolt), t.y + 1.0)) - 0.5;
	float jag = tear_noise(mx * 9.0 + t.y) * 0.05 + tear_noise(mx * 31.0) * 0.02 + abs(fract(bolt) - 0.5) * 0.10;
	return clamp(1.0 - deep * (0.30 + 0.62 * t.x) + (strip * 0.30 - jag) * min(deep * 2.0, 1.0), 0.08, 1.0);
}

// Có sợi vải rủ ở đây không: mx = mét theo bề ngang, down = cách mép rách bao nhiêu mét, len = sợi dài nhất.
bool strand(float mx, float down, float len, float far_k) {
	mx += sin(TIME * 2.3 + floor(mx * 3.0) * 1.7) * down * down * 0.12;
	float k = mx / 0.034;
	float h = tear_hash(vec2(floor(k), 3.0));
	return far_k < 0.95 && h > 0.30 + 0.5 * far_k && down < len * h * h && abs(fract(k) - 0.5) < 0.15 + 0.35 * far_k;
}

void vertex() {
	float sy = length(MODEL_MATRIX[1].xyz);
	float open = smoothstep(0.3, 0.9, sy);
	float seed = MODEL_MATRIX[3].x * 0.11 + MODEL_MATRIX[3].z * 0.07;
	float w = sin(TIME * 2.6 + UV.x * 5.0 + UV.y * 3.5 + seed) * 0.6
		+ sin(TIME * 0.8 + seed * 0.5) * 1.2;
	float up = 1.0 - furl * CUSTOM1.w;
	// Vải rách mất sức căng: phần dưới bay phần phật, túi gió xẹp.
	float rag = tear.x * UV.y;
	VERTEX += NORMAL * w * flutter * COLOR.r * open * up * (1.0 + 2.2 * rag);
	VERTEX += NORMAL * sin(TIME * 5.2 + UV.x * 23.0 + UV.y * 4.0 + seed) * 0.16 * rag * COLOR.r * open * up;
	// Gió giật: túi buồm thở ra thở vào.
	VERTEX += CUSTOM0.xyz * (fill * (1.0 - 0.45 * rag) - 1.0 + 0.07 * sin(TIME * 0.9 + seed) + 0.03 * sin(TIME * 2.3 + seed * 3.0)) * open * up;
	// Khi cuộn buồm (node bị ép dẹt theo Y): uốn thành bó tròn treo dưới xà thay vì một tấm phẳng.
	float roll = 1.0 - smoothstep(0.08, 0.5, sy);
	float sz = max(length(MODEL_MATRIX[2].xyz), 0.05);
	float gasket = 0.72 + 0.28 * abs(sin(UV2.x * 2.6));
	VERTEX.z -= roll * sin(UV.y * 3.14159) * 0.44 * gasket / sz;
	VERTEX.y -= roll * (1.0 - cos(UV.y * 6.28318)) * 0.16 * gasket / max(sy, 0.05);
	// Buồm dọc: vải dồn vào chỗ buộc, còn lại bó tròn có nếp.
	float k = smoothstep(0.0, 1.0, furl) * CUSTOM1.w;
	float ph = (UV.x + UV.y * 1.7) * 37.0;
	vec3 fold = vec3(cos(ph), sin(ph * 1.3) * 0.7, sin(ph)) * (0.11 + 0.05 * sin(UV2.x * 3.0 + UV2.y * 2.0));
	VERTEX = mix(VERTEX, CUSTOM1.xyz + fold, k);
	FURL = max(roll, k);
	BELLY = COLOR.g;
}

float stitch(float d, float w, float aa) {
	return 1.0 - smoothstep(w, w + max(aa, w * 0.5), abs(d));
}

void fragment() {
	vec3 base = tint;
	vec2 fw = max(fwidth(UV2), vec2(1e-5));
	float px = max(fw.x, fw.y);
	if (stripes > 0.0) {
		float f = fract(UV.x * stripes);
		float aa = fwidth(UV.x * stripes);
		base = mix(tint, tint2, smoothstep(0.5 - aa, 0.5 + aa, f));
	}
	// Buồm rách (AT1.9). Vải chỉ còn chỗ nào nối liền lên xà: mỗi khổ vải còn từ xà xuống tới `keep`, dưới đó là toạc mất,
	// mép toạc rủ sợi. Lỗ đạn nằm gọn trong ô của nó, không chạm nhau, nên không bao giờ cắt rời một mảnh vải lơ lửng.
	float burnt = 0.0;
	if (tear.x > 0.001 && FURL < 0.6) {
		float my = fw.y / max(fwidth(UV.y), 1e-6);      // mét trên một đơn vị UV.y
		float far_k = clamp(px / 0.02, 0.0, 1.0);        // nhìn xa: sợi nhỏ hơn điểm ảnh thì thôi vẽ
		float keep = torn_keep(UV.x, UV2.x, tear);
		float below = (UV.y - keep) * my;
		if (below > 0.0 && keep < 0.999) {
			if (!strand(UV2.x, below, 0.75, far_k)) {
				discard;
			}
			burnt = 0.35;
		} else if (keep < 0.999) {
			burnt = max(burnt, (1.0 - smoothstep(0.0, 0.14, -below)) * 0.55);
		}
		vec2 gcell = UV * vec2(4.0, 5.0);
		vec2 cell = floor(gcell);
		float h = tear_hash(cell + tear.y);
		if (below <= 0.0 && h < tear.x * 0.62) {
			vec2 c = vec2(0.34 + 0.32 * tear_hash(cell + tear.y + 3.1), 0.34 + 0.32 * tear_hash(cell + tear.y + 7.7));
			float r = (0.07 + 0.17 * tear_hash(cell + tear.y + 11.3)) * (0.7 + 0.5 * tear.x);
			vec2 d = gcell - cell - c;
			float rip = step(0.55, tear_hash(cell + tear.y + 5.9));      // vết toạc dọc thớ vải
			d *= vec2(mix(1.0, 2.6, rip), mix(1.0, 0.85, rip));
			float a = atan(d.y, d.x);
			float rr = r * (1.0 + 0.16 * sin(a * 3.0 + h * 40.0) + 0.09 * sin(a * 7.0 + h * 90.0) + 0.05 * sin(a * 17.0 + h * 13.0));
			float dist = length(d);
			if (dist < rr) {
				// Sợi đứt rủ từ mép trên của lỗ.
				float down = (d.y + sqrt(max(rr * rr - d.x * d.x, 0.0))) / 5.0 * my;
				if (!strand(UV2.x, down, 0.5, far_k)) {
					discard;
				}
				burnt = 0.35;
			} else {
				burnt = max(burnt, 1.0 - smoothstep(rr, rr + 0.07, dist));
			}
		}
	}
	float open = 1.0 - FURL;
	float n1 = texture(noise, UV2 * 0.041 + 0.13).r;
	float n2 = texture(noise, UV2 * vec2(0.17, 0.09) + 0.5).r;
	float weave = texture(cloth_a, UV2 * 1.7).r * 2.0;
	vec3 nt = texture(cloth_n, UV2 * 1.7).rgb;

	// Khổ vải 60 cm: mỗi khổ một sắc, hai đường chỉ kẹp mép chồng 4 cm (chỗ chồng hai lớp nên nắng qua ít hơn).
	float bolt = UV2.x / 0.60;
	float bi = floor(bolt);
	float bx = (fract(bolt) - 0.5) * 0.60;
	float lap = 1.0 - smoothstep(0.012, 0.015 + fw.x, 0.30 - abs(bx));
	float lap_k = clamp(0.024 / fw.x, 0.0, 1.0);
	float seam = stitch(0.30 - abs(bx) - 0.013, 0.0016, fw.x) * clamp(0.005 / fw.x, 0.0, 1.0);
	float tone = tear_hash(vec2(bi, 4.0)) - 0.5;
	// Băng cuốn: ba dải vải ngang có hàng dây bốc buồm ngắn thò ra.
	float reef = 0.0;
	float points = 0.0;
	for (int i = 0; i < 2; i++) {
		float at = 0.16 + 0.15 * float(i);
		float d = (UV.y - at) / max(fwidth(UV.y), 1e-6) * fw.y;
		reef = max(reef, 1.0 - smoothstep(0.075, 0.08 + fw.y, abs(d)));
		float along = (fract(UV2.x / 0.60 + 0.5) - 0.5) * 0.60 + 0.02 * sin(d * 14.0 + bi);
		points = max(points, stitch(along, 0.008, fw.x) * step(-0.04, d) * step(d, 0.42) * clamp(0.016 / fw.x, 0.0, 1.0));
	}
	reef *= open;
	points *= open;
	// Miếng vá: ô lưới 2,4 m, càng cũ càng nhiều; vải khác màu, đường chỉ khâu quanh.
	vec2 pc = UV2 / 2.4;
	vec2 pi2 = floor(pc);
	float ph = tear_hash(pi2 + 11.0);
	float patch_ = 0.0;
	float sew = 0.0;
	vec3 pcol = base;
	if (ph < age * 0.52 - 0.14) {
		vec2 c0 = (pi2 + 0.5) * 2.4 + (vec2(tear_hash(pi2 + 2.0), tear_hash(pi2 + 5.0)) - 0.5) * 0.9;
		float a = (tear_hash(pi2 + 8.0) - 0.5) * 0.7;
		vec2 d = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * (UV2 - c0);
		vec2 h = vec2(0.22 + 0.42 * tear_hash(pi2 + 21.0), 0.20 + 0.50 * tear_hash(pi2 + 31.0));
		vec2 e = h - abs(d) + (n2 - 0.5) * 0.05;
		float m = min(e.x, e.y);
		patch_ = smoothstep(0.0, px + 0.004, m);
		float dash = step(0.45, fract((e.x < e.y ? d.y : d.x) * 28.0));
		sew = stitch(m - 0.022, 0.004, px) * dash * patch_ * clamp(0.012 / px, 0.0, 1.0);
		float k = tear_hash(pi2 + 41.0);
		pcol = k < 0.45 ? base * 0.80 : (k < 0.80 ? mix(base, vec3(0.38, 0.30, 0.20), 0.45) : base * 1.12);
	}

	vec3 c = base * (1.0 + tone * (0.05 + 0.10 * age));
	c = mix(c, pcol, patch_);
	// Ố: vệt mưa chảy dọc từ xà, mốc ở chân buồm, khói bếp và thuốc súng.
	float rain = smoothstep(0.38, 0.92, texture(noise, vec2(UV2.x * 0.30, UV2.y * 0.022)).r) * (1.0 - 0.6 * UV.y);
	float mould = smoothstep(0.34, 1.02, n1 * 0.8 + n2 * 0.2 + 0.22 * UV.y + (0.5 - min(UV.x, 1.0 - UV.x)) * 0.10);
	c = mix(c, c * vec3(0.72, 0.62, 0.46), rain * (0.22 + 0.45 * age));
	c = mix(c, c * vec3(0.55, 0.50, 0.42), mould * (0.20 + 0.50 * age));
	// Nếp căng từ hai góc trên và dây bốc.
	float pull = sin(UV2.x * 5.3 + n2 * 4.0) * (1.0 - smoothstep(0.0, 0.35, UV.y));
	c *= 1.0 + pull * 0.035 * open;

	vec2 em = min(UV, 1.0 - UV) / max(fwidth(UV), vec2(1e-6)) * fw;
	float edge = min(em.x, em.y);
	float hem = (1.0 - smoothstep(0.10, 0.10 + px, edge)) * open;
	float rope = (1.0 - smoothstep(0.022, 0.022 + px, edge)) * open;
	c *= mix(1.0, mix(0.80, 1.05, sqrt(clamp(BELLY, 0.0, 1.0))), open);
	c *= 1.0 - 0.10 * lap * lap_k - 0.06 * reef - 0.10 * hem;
	c = mix(c, c * 0.45, max(seam * 0.7, sew));
	c = mix(c, vec3(0.40, 0.33, 0.22), points * 0.85);
	c = mix(c, vec3(0.34, 0.27, 0.18), rope * 0.85);
	// Cuốn lại: nếp gấp tối sáng, dây bọc quấn mỗi mét.
	float folds = 0.66 + 0.34 * abs(sin(UV2.y * 7.0 + sin(UV2.x * 1.3) * 0.8));
	float gk = stitch(fract(UV2.x / 1.2) * 1.2 - 0.6, 0.02, fw.x);
	c = mix(c, mix(c * folds, vec3(0.36, 0.29, 0.19), gk * 0.8), FURL);
	c *= mix(1.0, 0.3, burnt);
	ALBEDO = c * mix(1.0, weave, 1.0 - smoothstep(0.004, 0.03, px));
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	// Nắng xuyên qua vải: chỗ một lớp sáng ấm, chỗ chồng lớp / vá / băng cuốn tối hơn.
	float thin = (1.0 - 0.55 * max(max(lap * lap_k, reef), max(hem, patch_))) * (1.0 - 0.5 * mould * age);
	BACKLIGHT = pow(base, vec3(0.8)) * vec3(0.52, 0.45, 0.32) * thin * open;
	vec3 nn = normalize(NORMAL);
	// Mỗi khổ vải hơi phồng riêng, mép may lõm xuống.
	vec3 dpx = dFdx(VERTEX);
	vec3 dpy = dFdy(VERTEX);
	vec3 along_u = normalize(dpx * dFdy(UV2.y) - dpy * dFdx(UV2.y) + vec3(1e-7));
	if (dot(along_u, dpx * sign(dFdx(UV2.x) + 1e-9)) < 0.0) {
		along_u = -along_u;
	}
	nn = normalize(nn + along_u * (bx / 0.30) * abs(bx / 0.30) * 0.16 * lap_k + along_u * pull * 0.05 * open);
	nn = normalize(nn + along_u * (nt.x - 0.5) * 0.6 * (1.0 - smoothstep(0.002, 0.01, px)));
	NORMAL = nn;
}

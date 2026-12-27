shader_type spatial;
// Mặt biển. Hình lớn = sea_height() (khớp waves.gd), gợn nhỏ = sóng FFT (scripts/sea_fft.gd), bầu trời phản chiếu = ảnh nhỏ
// của scripts/atmos.gd. Tự tính nắng trong light() để vệt nắng đúng với độ gồ ghề còn lại ở từng khoảng cách.
render_mode world_vertex_coords, cull_disabled, ambient_light_disabled;

#include "res://shaders/song_goc.gdshaderinc"

uniform sampler2DArray wave_disp : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform sampler2DArray wave_slope : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform sampler2DArray wave_slope2 : filter_linear_mipmap, repeat_enable, hint_default_black;   // cùng ảnh, lọc thường (rẻ) cho hai lớp nhỏ
uniform vec3 fft_size = vec3(47.0, 13.0, 3.7);
uniform float fft_on = 1.0;
uniform sampler2D foam_tex : filter_linear_mipmap, repeat_enable, hint_default_black;   // R ren bọt, G bọt vụn, B vệt theo gió
uniform sampler2D wx_tex : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform sampler2D refl_tex : filter_linear_mipmap, repeat_disable, hint_default_black;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
// Ảnh cảnh phía sau mặt nước (đáy cát, đá, chân cột cầu): khúc xạ + hấp thụ theo độ sâu.
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;

uniform float rain_amt = 0.0;
uniform float storm_amt = 0.0;
uniform float wind_amt = 0.2;        // Waves.wind: 0,1 lặng .. 1 bão
uniform float cell0 = 0.004;         // khoảng cách hai đỉnh lưới chia cho khoảng cách tới camera
uniform vec3 center = vec3(0.0);

uniform vec3 sun_dir = vec3(0.3, 0.7, 0.4);
uniform vec3 sun_rgb = vec3(1.9, 1.8, 1.6);   // nắng (đêm: trăng) khi không có mây che
uniform vec3 sky_avg = vec3(0.1, 0.18, 0.3);  // ánh trời trung bình
uniform float sun_fix = 1.0;                  // nắng thật / nắng của đèn (đèn đã giảm vì mây che chỗ người chơi)
uniform vec4 cloud_at = vec4(0.0, 0.0, 17.0, 0.3);   // xy mây đã trôi, z cỡ ô (km), w độ phủ
uniform vec3 deep_color = vec3(0.0035, 0.021, 0.036);    // phần ánh sáng lòng nước hắt ngược lên
uniform vec3 shallow_color = vec3(0.030, 0.135, 0.130);
uniform vec3 absorb = vec3(0.42, 0.085, 0.060);          // nước hấp thụ (1/m): đỏ tắt nhanh nên nước nông ngả ngọc
uniform float soft = 0.4;                                // mờ thêm gợn nhỏ (mức mip): hạt quá mảnh thì khử răng cưa theo thời gian để lại vết ô lưới
uniform float ssr = 0.0;                                 // mức Cao: soi bóng tàu, bến, vách đá trên mặt nước

// Vệt nước sau tàu: xy = vị trí xz, z = hướng (rad), w = tốc độ.
uniform vec4 ship_data[8];
uniform vec4 ship_dims[8];
uniform vec4 ship_form[8];            // dáng thân ở mực nước (Ocean.form_of): x = giữa tàu, y = đuôi, z = độ nhọn mũi
uniform int ship_count = 0;
uniform vec2 boat_size = vec2(1.0);   // cỡ xuồng so với xuồng săn: (bề ngang, chiều dài)
uniform vec4 boat_mask = vec4(0.0);   // xuồng săn: xy = vị trí xz, z = hướng, w = 1 khi đang nổi
uniform vec4 boat_mask2 = vec4(0.0);  // chiếc xuồng thứ hai, cùng cỡ
uniform vec4 beast_data[8];           // cá lớn sát mặt: xy = vị trí xz, z = bán kính vùng ảnh hưởng
uniform int beast_count = 0;
uniform float hull_mask = 0.0;        // 1 = bỏ mặt nước nằm trong thân tàu số 0 (khi người chơi ở khoang dưới)

varying vec3 wpos;
varying vec2 flat_xz;     // toạ độ trước khi gợn nhỏ xô ngang: tra ảnh sóng
varying float v_rough;    // bình phương độ dốc chưa thấy được ở cỡ điểm ảnh này (= alpha^2 của mặt nhám)
varying float v_sun;
varying float v_foam;
varying float v_cloud;    // nắng còn lại dưới bóng mây (đổi chậm theo cây số nên tính ở đỉnh lưới là đủ)

vec2 hemi_uv(vec3 d) {
	d.y = max(d.y, 0.0);
	vec2 q = d.xz / (abs(d.x) + d.y + abs(d.z));
	return vec2(q.x + q.y, q.x - q.y) * 0.5 + 0.5;
}

float cloud_shade(vec2 p) {
	vec2 uv = (p * 0.001 + sun_dir.xz / max(sun_dir.y, 0.12) * 1.6) / cloud_at.z + cloud_at.xy;
	float n = textureLod(wx_tex, uv, 1.0).r * 0.80 + textureLod(wx_tex, uv * 2.7 + vec2(0.31, 0.17), 1.0).g * 0.20;
	return smoothstep(1.0 - cloud_at.w + 0.04, 1.0 - cloud_at.w + 0.22, n);
}

// Dáng nhìn từ trên, rộng tay: chỉ để bỏ mặt nước trong khoang tàu mình (hull_mask).
float hull_plan(float t, float low) {
	float pl = t < 0.38 ? pow(sin(t / 0.38 * 1.5708), 0.75) : (t > 0.7 ? mix(1.0, 0.72, pow((t - 0.7) / 0.3, 2.0)) : 1.0);
	return max(pl, low);
}

// Nửa bề ngang thật ở mực nước so với half_beam (đo ở mép boong): vỏ thắt vào phía dưới, lấy theo boong là viền bọt
// nằm rời khỏi mạn, đuôi tàu đứng yên cũng có mảng trắng.
float hull_line(int i, float t) {
	vec4 f = ship_form[i];
	float pl = t < 0.38 ? pow(sin(t / 0.38 * 1.5708), f.z) : (t > 0.7 ? mix(1.0, f.y, pow((t - 0.7) / 0.3, 1.8)) : 1.0);
	return max(pl * f.x, 0.03);
}

// Khoảng cách (m) từ điểm p tới mép thân tàu thứ i: âm là nằm trong thân.
float hull_dist(int i, vec2 p) {
	vec2 rel = p - ship_data[i].xy;
	float hd = ship_data[i].z;
	float lz = -dot(rel, vec2(-sin(hd), -cos(hd)));
	float lx = dot(rel, vec2(cos(hd), -sin(hd)));
	float hl = ship_dims[i].x;
	float dx = abs(lx) - ship_dims[i].y * hull_line(i, clamp(0.5 + lz / (2.0 * hl), 0.0, 1.0));
	float dz = abs(lz) - hl;
	return length(max(vec2(dx, dz), vec2(0.0))) + min(max(dx, dz), 0.0);
}

bool in_boat(vec4 m, vec2 at) {
	if (m.w < 0.5) {
		return false;
	}
	// Khớp dáng Whaleboat.half() ở mực nước.
	vec2 rel = at - m.xy;
	float x = dot(rel, vec2(cos(m.z), -sin(m.z))) / boat_size.x;
	float z = dot(rel, vec2(sin(m.z), cos(m.z))) / boat_size.y;
	float t = abs(z) / 3.9;
	return t < 0.9 && abs(x) < 1.18 * pow(1.0 - pow(t, 2.3), 0.75) * 0.80;
}

void vertex() {
	vec2 p = VERTEX.xz;
	flat_xz = p;
	float dist = distance(p, center.xz);
	float step_m = max(dist * cell0, 0.05);
	vec3 d = vec3(0.0);
	if (fft_on > 0.5) {
		// Chỉ dời đỉnh bằng phần sóng mà lưới ở đây còn vẽ nổi; phần nhỏ hơn đã có trong độ dốc từng điểm ảnh.
		vec3 lod = log2(max(vec3(step_m * 256.0) / fft_size, vec3(1.0))) + 0.5;
		d = textureLod(wave_disp, vec3(p / fft_size.x, 0.0), lod.x).xyz * (1.0 - smoothstep(90.0, 160.0, dist));
		if (dist < 24.0) {
			d += textureLod(wave_disp, vec3(p / fft_size.y, 1.0), lod.y).xyz * (1.0 - smoothstep(14.0, 24.0, dist));
		}
	}
	VERTEX.xz += d.xz;
	float h = 0.0;
	for (int i = 0; i < 6; i++) {
		float keep = 1.0 - smoothstep(0.10, 0.25, step_m * waves[i].z / 6.2832);
		h += waves[i].w * keep * sin(waves[i].z * (dot(waves[i].xy, VERTEX.xz) - wave_c[i] * wave_time));
	}
	VERTEX.y += h * amp_scale + d.y;
	wpos = VERTEX;
	v_cloud = mix(1.0, 0.30, cloud_shade(p));
	NORMAL = vec3(0.0, 1.0, 0.0);
}

float hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// Vòng nước mưa: mỗi ô một giọt, vòng loang ra rồi tắt.
vec2 rain_rings(vec2 p, float cell, float speed) {
	vec2 q = p / cell;
	vec2 id = floor(q);
	float ph = wave_time * speed + hash2(id) * 7.0;
	float n = floor(ph);
	float t = ph - n;
	vec2 c = vec2(hash2(id + n * 1.7), hash2(id - n * 2.3 + 9.1)) * 0.5 + 0.25;
	vec2 r = q - id - c;
	float l = length(r);
	float w = (l - t * 0.42) * 26.0;
	return r / max(l, 0.01) * sin(w) * exp(-w * w * 0.10) * (1.0 - t) * step(hash2(id * 1.3 + n), 0.75);
}

float lace(float amount, float tex) {
	return smoothstep(1.0 - amount, 1.0 - amount + 0.28, tex) * smoothstep(0.0, 0.15, amount);
}

void fragment() {
	// Khoét nước trong lòng xuồng (tàu lớn đổ bộ chèo hai chiếc).
	if (in_boat(boat_mask, wpos.xz) || in_boat(boat_mask2, wpos.xz)) {
		discard;
	}
	if (hull_mask > 0.5 && ship_count > 0) {
		vec2 mrel = wpos.xz - ship_data[0].xy;
		float mhd = ship_data[0].z;
		float mlz = -dot(mrel, vec2(-sin(mhd), -cos(mhd)));
		float mlx = dot(mrel, vec2(cos(mhd), -sin(mhd)));
		float mt = 0.5 + mlz / (2.0 * ship_dims[0].x);
		if (mt > -0.08 && mt < 1.06 && abs(mlx) < ship_dims[0].y * hull_plan(clamp(mt, 0.0, 1.0), 0.25) * 1.02 + 0.1) {
			discard;
		}
	}
	vec3 to_cam = CAMERA_POSITION_WORLD - wpos;
	float dist = length(to_cam);
	vec3 v = to_cam / max(dist, 0.001);
	vec2 dx = dFdx(flat_xz);
	vec2 dy = dFdy(flat_xz);
	float foot = sqrt(max(dot(dx, dx), dot(dy, dy)));    // một điểm ảnh phủ bao nhiêu mét mặt nước (chiều dài nhất)

	// ---- Độ dốc mặt nước ----
	float h = 0.0;
	vec2 g = vec2(0.0);
	float var = 0.0;
	for (int i = 0; i < 6; i++) {
		vec4 w = waves[i];
		float ph = w.z * (dot(w.xy, wpos.xz) - wave_c[i] * wave_time);
		float keep = 1.0 - smoothstep(0.15, 0.5, foot * w.z / 6.2832);
		float a = w.w * amp_scale;
		h += a * sin(ph) * mix(0.6, 1.0, keep);
		g += a * w.z * keep * cos(ph) * w.xy;
		var += a * a * w.z * w.z * 0.5 * (1.0 - keep * keep);
	}
	// Gió không đều: từng luồng làm mặt biển chỗ ráp chỗ lặng, nhìn xa thấy mảng đậm nhạt trôi theo gió.
	vec2 wd = waves[0].xy;
	vec2 wuv = vec2(dot(wpos.xz, wd), dot(wpos.xz, vec2(-wd.y, wd.x)));
	float gust = textureLod(wx_tex, wuv * vec2(0.0016, 0.0031) - vec2(wave_time * 0.004, 0.0), 1.0).g;
	gust = mix(mix(0.62, 1.22, gust), 1.0, storm_amt * 0.6);
	float wind_k = sqrt(clamp(wind_amt * 1.4 + 0.25, 0.3, 1.6));
	float small = gust * wind_k;
	float jac = 0.0;
	vec4 s0 = texture(wave_slope, vec3(flat_xz / fft_size.x, 0.0), soft);
	// Lớp giữa xoay đi một góc để ô lặp không trùng hàng với lớp lớn.
	vec4 s1 = texture(wave_slope2, vec3(flat_xz / fft_size.y, 1.0), soft);
	vec4 s2 = texture(wave_slope2, vec3(flat_xz / fft_size.z, 2.0), soft);
	g += (s0.xy + s1.xy + s2.xy) * small;
	var += (max(s0.w - dot(s0.xy, s0.xy), 0.0) + max(s1.w - dot(s1.xy, s1.xy), 0.0) + max(s2.w - dot(s2.xy, s2.xy), 0.0)) * small * small;
	jac = s0.z * 0.75 + s1.z * 0.5;
	if (rain_amt > 0.01) {
		float nr = rain_amt * (1.0 - smoothstep(14.0, 45.0, dist));
		if (nr > 0.01) {
			g += (rain_rings(wpos.xz, 0.55, 1.7) + rain_rings(wpos.xz + 3.3, 0.38, 2.1) + rain_rings(wpos.xz.yx + 7.7, 0.8, 1.3)) * 0.42 * nr;
		}
		var += 0.020 * rain_amt * smoothstep(8.0, 45.0, dist);
	}
	vec3 nw = normalize(vec3(-g.x, 1.0, -g.y));
	var += 0.0007;
	v_rough = var;
	v_foam = 0.0;
	v_sun = sun_fix * v_cloud;

	if (!FRONT_FACING) {
		// ---- Từ dưới nước nhìn lên: trong vòng Snell thấy trời, ngoài vòng mặt nước soi lại lòng nước ----
		vec3 nd = -nw;
		NORMAL = normalize((VIEW_MATRIX * vec4(nd, 0.0)).xyz);
		float c = clamp(dot(v, nd), 0.0, 1.0);
		vec3 up = refract(-v, nd, 1.333);
		vec3 water = (sky_avg * vec3(0.10, 0.55, 0.60) + sun_rgb * max(sun_dir.y, 0.0) * vec3(0.004, 0.045, 0.055)) * 0.8;
		vec3 col = water;
		if (dot(up, up) > 0.1) {
			float fr = 0.02 + 0.98 * pow(1.0 - clamp(up.y, 0.0, 1.0), 5.0);
			vec3 sky = textureLod(refl_tex, hemi_uv(normalize(vec3(up.x, max(up.y, 0.02), up.z))), 1.5).rgb;
			sky += sun_rgb * (pow(max(dot(up, sun_dir), 0.0), 220.0) * 9.0 + pow(max(dot(up, sun_dir), 0.0), 12.0) * 0.35);
			col = mix(sky * vec3(0.72, 0.94, 0.96), water, fr);
		}
		ALBEDO = vec3(0.0);
		EMISSION = col;
		ROUGHNESS = 0.3;
		SPECULAR = 0.0;
		ALPHA = 0.92;
	} else {

	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);

	// ---- Độ sâu nước (từ depth buffer) ----
	float depth_raw = texture(depth_tex, SCREEN_UV).x;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth_raw, 1.0);
	view.xyz /= view.w;
	// Vật nằm TRƯỚC mặt nước (dây, cột buồm) không phải là "nước nông": coi như nước sâu để khỏi vẽ bọt.
	float depth_diff = -view.z + VERTEX.z;
	float water_depth = depth_diff < -0.05 ? 100.0 : max(0.0, depth_diff);
	// Thân tàu dưới mặt nước không phải đáy nông: quanh tàu vẫn là nước sâu, chỉ có viền bọt vỡ sát mạn.
	float hull_foam = 0.0;
	float hull_near = 0.0;
	float hull_ao = 1.0;
	vec3 bot = (INV_VIEW_MATRIX * vec4(view.xyz, 1.0)).xyz;    // điểm nhìn thấy sau mặt nước
	float on_hull = 0.0;                                       // 1 = điểm đó là thân tàu chìm, không phải đáy nông
	float wob = textureLod(foam_tex, wpos.xz * 0.045 + vec2(wave_time * 0.013, -wave_time * 0.009), 2.0).g;
	float wake = 0.0;
	float churn = 0.0;
	vec2 wake_g = vec2(0.0);
	for (int i = 0; i < 8; i++) {
		if (i >= ship_count) {
			break;
		}
		vec2 rel = wpos.xz - ship_data[i].xy;
		if (dot(rel, rel) > 160000.0) {
			continue;
		}
		float hl = ship_dims[i].x;
		float hb = ship_dims[i].y;
		float hd = ship_data[i].z;
		float lz = -dot(rel, vec2(-sin(hd), -cos(hd)));
		float lx = dot(rel, vec2(cos(hd), -sin(hd)));
		float sp = clamp(ship_data[i].w / 12.0, 0.0, 1.0);
		if (on_hull < 0.5 && water_depth < 60.0 && abs(lz) < hl + 60.0 && abs(lx) < hb + 60.0 && hull_dist(i, bot.xz) < 1.5) {
			on_hull = 1.0;
		}
		// Ngoài vùng sát mạn và ngoài nêm sóng sau tàu thì con tàu này không ảnh hưởng gì tới điểm này.
		if (lz < -hl - 14.0 || abs(lx) > hb + 14.0 + max(lz + hl, 0.0) * 0.60) {
			continue;
		}
		if (abs(lz) < hl + 12.0 && abs(lx) < hb + 12.0) {
			float d0 = hull_dist(i, wpos.xz);
			hull_near = max(hull_near, 1.0 - smoothstep(4.0, 9.0, d0));
			float t = clamp(0.5 + lz / (2.0 * hl), 0.0, 1.0);
			// Nước rẽ ở mũi rồi chạy dọc mạn: bọt dày ở mũi, mỏng giữa thân, dày lại sau lái.
			float hw = mix(0.35, 0.55 + 2.4 * sp * mix(1.0, 0.45, smoothstep(0.05, 0.5, t)), min(sp * 3.0, 1.0)) * mix(0.55, 1.5, wob);
			hull_foam = max(hull_foam, (1.0 - smoothstep(0.0, hw, d0)) * (0.42 + 0.58 * sp));
			hull_ao = min(hull_ao, mix(0.45, 1.0, smoothstep(0.0, 2.5, d0)));
		}
		if (sp < 0.02) {
			continue;
		}
		// Lằn nước sau lái: nước bọt khí cuộn lên, loe rất chậm; bọt tan dần còn mặt nước lì hơn chung quanh.
		float bh = max(lz - hl * 0.8, 0.0);
		float mean = (textureLod(foam_tex, vec2(lz * 0.006, hd) + ship_data[i].xy * 0.0004, 4.0).g - 0.5) * min(bh * 0.05, 3.0);
		float width = hb * (0.55 + 0.25 * sp) + bh * 0.055;
		float core = step(0.0, lz - hl * 0.8) * (1.0 - smoothstep(width * 0.15, width * 1.15, abs(lx + mean)));
		wake = max(wake, core * sp * (exp(-bh / (6.0 + 13.0 * sp)) * 0.72 + 0.42 * exp(-bh / (70.0 * sp + 6.0))));
		churn = max(churn, core * sp * exp(-bh / (150.0 * sp + 8.0)));
		// Sóng Kelvin: hai cánh xoè 19 độ, trong nêm là sóng ngang.
		float along = lz + hl * 0.92;
		if (along > 0.0) {
			float arm_x = hb * 0.35 + along * 0.345;
			float off = abs(lx) - arm_x;
			float kw = 9.8 / max(ship_data[i].w * ship_data[i].w, 4.0);
			float env = exp(-pow(off / (0.7 + along * 0.045), 2.0)) * exp(-along / (110.0 * sp + 4.0));
			float ph = kw * 1.45 * (along * 0.82 + abs(lx) * 0.60);
			vec2 dirw = normalize(vec2(sign(lx) * 0.60, 0.82));
			vec2 lg = dirw * cos(ph) * env * 0.34 * sp;
			wake_g += vec2(cos(hd), -sin(hd)) * lg.x - vec2(-sin(hd), -cos(hd)) * lg.y;
			wake = max(wake, env * sp * smoothstep(0.35, 1.0, sin(ph)) * 0.62 * exp(-along / (34.0 * sp + 6.0)));
		}
	}
	if (dot(wake_g, wake_g) > 0.00001 || churn > 0.01) {
		g = g * (1.0 - churn * 0.35) + wake_g;
		nw = normalize(vec3(-g.x, 1.0, -g.y));
		NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	}
	water_depth = mix(water_depth, 100.0, hull_near);
	// Xuồng săn: thân chìm sát mặt nước không được coi là bãi cạn (không nổi viền bọt trắng).
	if (boat_mask.w > 0.5) {
		vec2 nrel = wpos.xz - boat_mask.xy;
		float nx = dot(nrel, vec2(cos(boat_mask.z), -sin(boat_mask.z)));
		float nz = dot(nrel, vec2(sin(boat_mask.z), cos(boat_mask.z)));
		water_depth = mix(100.0, water_depth, smoothstep(1.0, 1.5, length(vec2(nx / (1.35 * boat_size.x), nz / (4.3 * boat_size.y)))));
	}
	// Cá lớn bơi sát mặt không phải đáy cát nông: không nổi viền bọt, không ngả ngọc; thân vẫn thấy mờ qua nước.
	float beast_near = 0.0;
	for (int i = 0; i < 8; i++) {
		if (i >= beast_count) {
			break;
		}
		beast_near = max(beast_near, 1.0 - smoothstep(beast_data[i].z, beast_data[i].z * 1.3, distance(wpos.xz, beast_data[i].xy)));
	}
	water_depth = mix(water_depth, 100.0, step(0.01, beast_near));

	// ---- Nhìn xuyên nước ----
	// Lệch ảnh đáy theo gợn sóng; chỗ lệch tới là vật nổi TRƯỚC mặt nước (chân người, mạn tàu) thì thôi không lệch.
	vec2 edge = min(SCREEN_UV, 1.0 - SCREEN_UV);
	float rfade = smoothstep(0.0, 0.08, min(edge.x, edge.y));
	vec3 nflat = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec2 ruv = SCREEN_UV + (NORMAL.xy - nflat.xy) * 0.10 * rfade * clamp(water_depth / 2.5, 0.0, 1.0) / (1.0 + dist * 0.06);
	float rd = textureLod(depth_tex, ruv, 0.0).x;
	vec4 rview = INV_PROJECTION_MATRIX * vec4(ruv * 2.0 - 1.0, rd, 1.0);
	rview.xyz /= rview.w;
	float rdiff = -rview.z + VERTEX.z;
	if (rdiff < 0.05) {
		ruv = SCREEN_UV;
		rdiff = water_depth;
	}
	float path = mix(max(rdiff, 0.0), 100.0, hull_near);
	path = path * (1.0 + 1.2 * beast_near) + 0.35 * beast_near;
	float slant = clamp(abs(to_cam.y) / max(dist, 0.001) + 0.08, 0.0, 1.0);
	// Độ sâu thẳng đứng: từ mặt nước tới đáy nhìn thấy ở điểm ảnh này. Nhìn sượt qua cả quãng nước dài (đỉnh sóng che trước bãi
	// đảo xa) thì cũng là nước sâu.
	float vdepth = on_hull > 0.5 || water_depth >= 99.0 ? 100.0 : max(max(wpos.y - bot.y, 0.0), water_depth * 0.05);
	vec3 trans = exp(-absorb * path * (1.0 + storm_amt)) * (1.0 - 0.3 * beast_near);
	// Đáy sâu quá vài mét thì coi như không thấy (đáy đảo có mép lưới bậc thang ở ~10 m sâu).
	trans *= 1.0 - smoothstep(1.8, 6.5, path * slant);
	vec3 bottom = vec3(0.0);
	if (path * slant < 6.5) {
		bottom = textureLod(screen_tex, ruv, 0.0).rgb;
	}

	// ---- Lòng nước ----
	float sun_up = max(sun_dir.y, 0.0);
	vec3 sun_here = sun_rgb * v_cloud;
	vec3 light_in = sky_avg + sun_here * sun_up * 0.9;
	// Nước nông ngả ngọc là nhờ đáy CÁT hắt sáng lên; đá sẫm, xác tàu, đồ chìm lơ lửng thì không.
	float sandy = smoothstep(0.03, 0.14, dot(bottom, vec3(0.3333)) / max(dot(light_in, vec3(0.3333)), 0.0001));
	vec3 body = mix(shallow_color, deep_color, max(smoothstep(0.4, 6.5, vdepth), 0.85 * (1.0 - sandy) * step(vdepth, 6.5)));
	body = mix(body, vec3(0.016, 0.034, 0.038), storm_amt * 0.6);
	body = mix(body, vec3(0.055, 0.150, 0.150), churn * 0.40);     // bọt khí li ti trong lằn nước: sáng, ngả ngọc
	// Đá ngầm sâu vài mét: nước trước nó đã hắt sáng, nên không thể tối hơn vùng nước sâu bên cạnh (kẻo thành mảng sẫm sắc cạnh in trên mặt biển).
	bottom = max(bottom, body * light_in * 0.92 * smoothstep(1.2, 4.0, vdepth));
	// Nắng xuyên ngọn sóng: nhìn ngược nắng, chỗ sóng dựng mỏng thì ửng ngọc.
	float hk = clamp(h / (1.0 * max(amp_scale, 0.5)), -1.0, 1.0);
	float low = 1.0 - smoothstep(0.25, 0.9, sun_dir.y) * 0.8;
	float back = length(v.xz) * low * pow(max(dot(normalize(-v.xz + vec2(0.0001)), normalize(sun_dir.xz + vec2(0.0001))), 0.0), 3.0);
	float facing = clamp(dot(g, normalize(-v.xz + vec2(0.0001))) * 2.2 + 0.25, 0.0, 1.0);
	vec3 sss = vec3(0.010, 0.075, 0.062) * sun_here * smoothstep(-0.1, 0.9, hk) * (0.10 + back * facing * 1.5) * (1.0 - storm_amt * 0.7);
	sss += vec3(0.006, 0.045, 0.040) * sky_avg * smoothstep(0.0, 0.9, hk) * 2.0;

	// ---- Phản chiếu ----
	float sig = sqrt(var);
	float nv = max(dot(nw, v), 0.0);
	// Fresnel trung bình của mặt gồ ghề (sóng nhỏ hơn điểm ảnh): nhìn xiên không trắng xoá như gương phẳng.
	float fres = 0.02 + 0.98 * pow(1.0 - nv, 5.0 * exp(-2.69 * sig)) / (1.0 + 22.7 * pow(sig, 1.5));
	vec3 r = reflect(-v, nw);
	r.y = abs(r.y) + sig * 0.55;
	r = normalize(r);
	vec3 refl = textureLod(refl_tex, hemi_uv(r), clamp(3.0 + 1.3 * nv + sig * 9.0, 0.0, 4.8)).rgb;
	if (ssr > 0.5 && storm_amt < 0.4 && fres > 0.05 && dist < 160.0) {
		// Dò trên ảnh cảnh: bóng mạn tàu, cọc bến, vách đá. Trượt ra ngoài khung hoặc trúng vật ở trước thì lấy trời.
		vec3 vr = normalize((VIEW_MATRIX * vec4(normalize(mix(r, reflect(-v, vec3(0.0, 1.0, 0.0)), 0.35)), 0.0)).xyz);
		float st = 0.5 + dist * 0.035;
		vec3 q = VERTEX + vr * st * (0.35 + 0.9 * hash2(FRAGCOORD.xy));
		for (int i = 0; i < 9; i++) {
			vec4 cp = PROJECTION_MATRIX * vec4(q, 1.0);
			vec2 suv = cp.xy / cp.w * 0.5 + 0.5;
			if (cp.w <= 0.0 || suv.x < 0.0 || suv.x > 1.0 || suv.y < 0.0 || suv.y > 1.0) {
				break;
			}
			float sd = textureLod(depth_tex, suv, 0.0).x;
			vec4 sv = INV_PROJECTION_MATRIX * vec4(suv * 2.0 - 1.0, sd, 1.0);
			float gap = sv.z / sv.w - q.z;          // > 0: vật ở gần camera hơn điểm đang dò
			if (gap > 0.0) {
				if (gap < st * 1.6 + 0.4 && sd > 0.0) {
					vec2 ed = smoothstep(vec2(0.0), vec2(0.08), min(suv, 1.0 - suv));
					vec3 hit = (INV_VIEW_MATRIX * vec4(sv.xyz / sv.w, 1.0)).xyz;
					refl = mix(refl, textureLod(screen_tex, suv, 0.0).rgb, ed.x * ed.y * smoothstep(-0.1, 0.5, hit.y) * (1.0 - smoothstep(100.0, 160.0, dist)) * smoothstep(0.05, 0.09, fres));
				}
				break;
			}
			q += vr * st;
			st *= 1.45;
		}
	}
	refl *= hull_ao;

	// ---- Bọt ----
	// Tính LƯỢNG bọt trước, chỗ nào có mới đọc ảnh ren bọt: phần lớn mặt biển lúc êm không có bọt nào.
	float t = wave_time;
	float windy = smoothstep(0.12, 0.95, wind_amt) + storm_amt * 0.25;
	float a_cap = 0.0;
	float a_old = 0.0;
	if (windy > 0.03) {
		// Sóng bạc đầu: đỉnh con sóng lớn, nơi luồng gió mạnh và gợn nhỏ đang gấp lại. Bọt cũ tan mỏng thành màng ren ở sườn sau.
		float patchy = textureLod(wx_tex, wuv * vec2(0.011, 0.019) - vec2(t * 0.012, 0.0), 0.0).g;
		float crest = smoothstep(0.30, 1.05, hk + jac * 0.5);
		a_cap = clamp(crest * smoothstep(0.90 - windy * 0.48, 1.12 - windy * 0.42, patchy * 0.72 + jac * 0.55) * 1.15, 0.0, 0.74);     // chừa kẽ: phủ kín thì thành mảng xám phẳng
		a_old = clamp((jac * 0.40 + 0.34 * smoothstep(0.45, 0.95, patchy)) * windy * mix(0.55, 1.15, smoothstep(-0.8, 0.6, hk)), 0.0, 0.62);
	}
	// Ven bờ: từng đợt sóng vỡ chạy vào bãi, để lại màng bọt loang.
	float shore = 1.0 - smoothstep(0.0, 2.3, vdepth);
	float a_shore = 0.0;
	if (shore > 0.001) {
		float sw = vdepth * 3.4 + t * 0.62 + wob * 2.6;
		float front = pow(0.5 + 0.5 * sin(sw), 5.0);
		float tail = 0.5 + 0.5 * sin(sw - 1.1);
		a_shore = clamp(shore * (0.25 + 0.75 * front) * 0.95 + (1.0 - smoothstep(0.0, 0.22, vdepth)) * 0.55 + shore * tail * 0.20, 0.0, 1.0);
	}
	float a_hull = clamp(hull_foam * 1.25, 0.0, 1.0);
	float a_wake = clamp(wake, 0.0, 1.0);
	float foam = 0.0;
	float fine = 0.5;
	float body_f = 0.5;     // chỗ dày chỗ mỏng trong đám bọt
	if (max(max(max(a_cap, a_old), max(a_shore, a_hull)), a_wake) > 0.05 || wind_amt > 0.45) {
		float px = log2(max(foot * float(textureSize(foam_tex, 0).x), 0.0001));
		float f1 = textureLod(foam_tex, wpos.xz * 0.110 + vec2(t * 0.010, -t * 0.007), px - 3.18).r;
		float f2 = textureLod(foam_tex, wpos.xz * 0.37 + vec2(-t * 0.017, t * 0.012), px - 1.43).r;
		fine = textureLod(foam_tex, wpos.xz * 0.61 + vec2(t * 0.02, t * 0.016), px - 0.71).g;
		float web = f1 * 0.62 + f2 * 0.38;
		body_f = web * 0.6 + fine * 0.4;
		foam = lace(a_cap, web * 0.75 + fine * 0.25) * 0.95;
		foam = max(foam, lace(a_old, web) * 0.40);
		if (wind_amt > 0.45) {
			// Trời nổi: vệt bọt dài theo gió.
			float streak = textureLod(foam_tex, wuv * vec2(0.010, 0.030) - vec2(t * 0.006, 0.0), px - 5.06).b;
			foam = max(foam, streak * smoothstep(0.45, 1.0, wind_amt) * (0.22 + 0.45 * storm_amt) * smoothstep(0.35, 0.8, f1));
		}
		foam = max(foam, lace(a_shore, web * 0.7 + fine * 0.3) * 0.9);
		foam = max(foam, lace(a_hull, web * 0.6 + fine * 0.4));
		foam = clamp(max(foam, lace(a_wake, web * 0.7 + fine * 0.3) * 0.95), 0.0, 1.0);
	}
	v_foam = foam;

	float opaque_k = 1.0 - dot(trans, vec3(0.3333));
	ALBEDO = vec3(0.80, 0.84, 0.85) * foam * mix(0.62, 1.05, smoothstep(0.15, 0.75, body_f));
	vec3 water_col = bottom * trans + (body * light_in + sss) * opaque_k;
	EMISSION = (water_col * (1.0 - fres) + refl * fres) * (1.0 - foam) + ALBEDO * sky_avg * 1.1;
	ROUGHNESS = 0.3;
	SPECULAR = 0.35;
	METALLIC = 0.0;
	ALPHA = 1.0;
	}
}

void light() {
	float nl = max(dot(NORMAL, LIGHT), 0.0);
	// Đèn lồng giữa ban ngày chìm hẳn trong ánh trời, tối xuống mới thấy bóng đèn loang trên mặt nước.
	float lum = dot(sky_avg, vec3(0.3333)) * 20.0;
	vec3 col = LIGHT_COLOR * ATTENUATION * (LIGHT_IS_DIRECTIONAL ? v_sun : 1.0 / (1.0 + lum * lum));
	DIFFUSE_LIGHT += col * nl / PI;
	if (SPECULAR_AMOUNT > 0.0 && nl > 0.0) {
		// Vệt nắng: phân bố độ dốc Beckmann với độ gồ ghề còn lại của điểm ảnh.
		vec3 hv = normalize(VIEW + LIGHT);
		float nh = max(dot(NORMAL, hv), 0.001);
		float vh = max(dot(VIEW, hv), 0.0);
		float nv = max(dot(NORMAL, VIEW), 0.04);
		float a2 = clamp(v_rough + (LIGHT_IS_DIRECTIONAL ? 0.0 : 0.004), 0.0008, 0.5);
		float c2 = nh * nh;
		float D = exp((c2 - 1.0) / (a2 * c2)) / (PI * a2 * c2 * c2);
		float k = sqrt(a2) * 0.5;
		float V = 0.25 / ((nl * (1.0 - k) + k) * (nv * (1.0 - k) + k));
		float F = 0.02 + 0.98 * pow(1.0 - vh, 5.0);
		SPECULAR_LIGHT += col * min(D * V * F * nl, 60.0) * (1.0 - v_foam);
	}
}

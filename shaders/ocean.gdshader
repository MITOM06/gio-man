shader_type spatial;
// Ánh sáng nền / phản chiếu trời tự tính (bỏ bản đồ phản xạ 128 px của Godot: mây phản chiếu bị vỡ ô).
render_mode world_vertex_coords, cull_disabled, ambient_light_disabled;

// Sóng: xy = hướng (đã chuẩn hoá), z = số sóng k, w = biên độ. Khớp với scripts/waves.gd.
uniform vec4 wave0;
uniform vec4 wave1;
uniform vec4 wave2;
uniform vec4 wave3;
uniform vec4 wave_c;
uniform float wave_time = 0.0;
// Thời tiết: hệ số biên độ sóng (khớp Waves.amp_scale), mưa (gợn mặt nước), bão (biển xám, nhiều bọt).
uniform float amp_scale = 1.0;
uniform float rain_amt = 0.0;
uniform float storm_amt = 0.0;
uniform float wind_amt = 0.2;     // Waves.wind: 0,1 lặng .. 1 bão — quyết định bao nhiêu ngọn sóng bạc đầu

uniform vec3 center = vec3(0.0);
uniform float fade_start = 520.0;
uniform float fade_end = 790.0;
uniform float is_far = 0.0;
uniform float hole_radius = 770.0;

uniform vec3 deep_color : source_color = vec3(0.010, 0.075, 0.15);
uniform vec3 mid_color : source_color = vec3(0.020, 0.16, 0.25);
uniform vec3 shallow_color : source_color = vec3(0.10, 0.52, 0.50);
uniform vec3 foam_color : source_color = vec3(0.93, 0.97, 1.0);
// Bầu trời để phản chiếu: daynight.gd chép từ shaders/sky.gdshader mỗi khung (menu: ocean.gd đọc từ Environment).
uniform vec3 sky_top : source_color = vec3(0.16, 0.38, 0.72);
uniform vec3 sky_hor : source_color = vec3(0.66, 0.80, 0.92);
uniform vec3 sun_color : source_color = vec3(1.0, 0.96, 0.88);
uniform float sky_energy = 1.0;
uniform float amb_energy = 0.7;
uniform float cloud_cover = 0.34;
uniform vec2 cloud_shift = vec2(0.0);
uniform sampler2D cloud_noise : hint_default_black, repeat_enable, filter_linear_mipmap;
uniform vec3 sun_dir = vec3(0.3, 0.7, 0.4);
uniform float sun_power = 1.0;
// 0 ngày .. 1 đêm: ban đêm sun_* là trăng (daynight.gd), thêm vệt trăng sắc và ánh trời đêm trên mặt nước.
uniform float night_amt = 0.0;

uniform sampler2D detail_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D foam_noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
// Ảnh cảnh phía sau mặt nước (đáy cát, đá, chân cột cầu): khúc xạ + hấp thụ theo độ sâu.
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
// Hệ số hấp thụ ánh sáng của nước (1/m): đỏ tắt nhanh, lục / lam đi xa nên nước nông ngả xanh ngọc.
uniform vec3 absorb = vec3(0.45, 0.10, 0.075);

// Vệt nước sau tàu: xy = vị trí xz, z = hướng (rad), w = tốc độ.
uniform vec4 ship_data[8];
uniform vec4 ship_dims[8];
uniform int ship_count = 0;
uniform vec2 boat_size = vec2(1.0);   // cỡ xuồng so với xuồng săn: (bề ngang, chiều dài)
uniform vec4 boat_mask = vec4(0.0);   // xuồng săn: xy = vị trí xz, z = hướng, w = 1 khi đang nổi
uniform vec4 boat_mask2 = vec4(0.0);  // chiếc xuồng thứ hai, cùng cỡ
uniform vec4 beast_data[8];          // cá lớn sát mặt: xy = vị trí xz, z = bán kính vùng ảnh hưởng
uniform int beast_count = 0;
uniform float hull_mask = 0.0;   // 1 = bỏ mặt nước nằm trong thân tàu số 0 (khi người chơi ở khoang dưới)

varying vec3 wpos;
varying float fade;

void add_wave(vec4 w, float c, vec2 p, inout float h, inout vec2 g) {
	float ph = w.z * (dot(w.xy, p) - c * wave_time);
	h += w.w * amp_scale * sin(ph);
	g += w.w * amp_scale * w.z * cos(ph) * w.xy;
}

// Gợn ngắn chỉ để làm mặt nước (pháp tuyến), không đổi hình lưới / độ nổi tàu: hướng xz, bước sóng (m), độ dốc.
// Tắt dần theo khoảng cách để khỏi nhiễu răng cưa ở xa.
const vec4 CHOP[6] = {
	vec4(0.96, 0.28, 9.0, 0.065),
	vec4(0.70, 0.71, 6.3, 0.060),
	vec4(0.99, -0.12, 4.4, 0.055),
	vec4(0.45, 0.89, 3.1, 0.050),
	vec4(0.88, -0.47, 2.2, 0.045),
	vec4(0.62, 0.30, 1.5, 0.040)
};

vec2 chop_grad(vec2 p, float t, float dist, float graze, out float hs) {
	vec2 g = vec2(0.0);
	hs = 0.0;
	for (int i = 0; i < 6; i++) {
		vec4 c = CHOP[i];
		vec2 d = normalize(c.xy);
		float k = 6.2831853 / c.z;
		float sp = sqrt(9.8 / k);
		float vis = 1.0 - smoothstep(c.z * 5.0 * graze, c.z * 22.0 * graze, dist);
		if (vis <= 0.0) {
			continue;
		}
		float ph = k * (dot(d, p) - sp * t) + float(i) * 1.7;
		float a = c.w / k * vis;
		hs += a * sin(ph);
		g += a * k * cos(ph) * d;
	}
	return g;
}

// Màu bầu trời theo hướng r (cùng công thức với sky.gdshader, bớt chi tiết): dải màu + mây.
// rc: hướng phản xạ của mặt nước làm phẳng bớt, chỉ dùng để tra mây (tra theo từng gợn nhỏ thì mây vỡ
// thành mảng lốm đốm, rõ nhất lúc hoàng hôn).
vec3 sky_reflect(vec3 r, vec3 rc) {
	float up = max(r.y, 0.0);
	vec3 c = mix(sky_hor, sky_top, pow(up, 0.45));
	float upc = max(rc.y, 0.0);
	vec2 uv = rc.xz / (upc + 0.16) * 0.55;
	float n = texture(cloud_noise, uv * 0.23 + cloud_shift).r * 0.68
		+ texture(cloud_noise, uv * 0.71 + cloud_shift * 1.7 + vec2(0.37, 0.11)).r * 0.32;
	float edge = mix(0.72, 0.18, cloud_cover);
	float d = smoothstep(edge, edge + 0.22, n) * smoothstep(0.004, 0.16, upc);
	float lum = dot(sky_hor, vec3(0.299, 0.587, 0.114));
	vec3 cc = mix(mix(sky_hor, sky_top, 0.35) * 0.85, vec3(lum) * 0.62 + sun_color * sun_power * 0.4 * clamp(lum * 1.6, 0.0, 1.0), 0.7);
	// Mặt trời thấp (hoàng hôn / bình minh): mây nâu vàng trên nước tím tương phản quá mạnh -> lốm đốm; giảm bớt.
	float sun_hi = smoothstep(0.04, 0.4, sun_dir.y);
	c = mix(c, cc, d * mix(0.22, 0.65, max(sun_hi, night_amt)));
	float sd = max(dot(r, sun_dir), 0.0);
	c += sun_color * sun_power * pow(sd, 6.0) * 0.12;
	vec3 o = c * sky_energy;
	// Đêm: vệt trăng sắc trên sóng + trời đêm phản chiếu đủ để thấy mặt biển (trước gần như đen).
	o += sun_color * sun_power * pow(sd, 220.0) * 3.0 * night_amt;
	o += vec3(0.035, 0.055, 0.095) * night_amt * (0.6 + 0.4 * (1.0 - up));
	return o;
}

// Khoảng cách (m) từ điểm p tới mép thân tàu thứ i: âm là nằm trong thân.
float hull_dist(int i, vec2 p) {
	vec2 rel = p - ship_data[i].xy;
	float hd = ship_data[i].z;
	float lz = -dot(rel, vec2(-sin(hd), -cos(hd)));
	float lx = dot(rel, vec2(cos(hd), -sin(hd)));
	float hl = ship_dims[i].x;
	float t = clamp(0.5 + lz / (2.0 * hl), 0.0, 1.0);
	float pl = t < 0.38 ? pow(sin(t / 0.38 * 1.5708), 0.75) : (t > 0.7 ? mix(1.0, 0.72, pow((t - 0.7) / 0.3, 2.0)) : 1.0);
	float dx = abs(lx) - ship_dims[i].y * max(pl, 0.12);
	float dz = abs(lz) - hl;
	return length(max(vec2(dx, dz), vec2(0.0))) + min(max(dx, dz), 0.0);
}

void vertex() {
	vec2 p = VERTEX.xz;
	float d = distance(p, center.xz);
	fade = is_far > 0.5 ? 0.0 : 1.0 - smoothstep(fade_start, fade_end, d);
	float h = 0.0;
	vec2 g = vec2(0.0);
	add_wave(wave0, wave_c.x, p, h, g);
	add_wave(wave1, wave_c.y, p, h, g);
	add_wave(wave2, wave_c.z, p, h, g);
	add_wave(wave3, wave_c.w, p, h, g);
	VERTEX.y += h * fade;
	wpos = VERTEX;
	NORMAL = normalize(vec3(-g.x * fade, 1.0, -g.y * fade));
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

void fragment() {
	if (is_far > 0.5 && distance(wpos.xz, center.xz) < hole_radius) {
		discard;
	}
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
		if (mt > -0.08 && mt < 1.06) {
			float tt = clamp(mt, 0.0, 1.0);
			float pl = tt < 0.38 ? pow(sin(tt / 0.38 * 1.5708), 0.75) : (tt > 0.7 ? mix(1.0, 0.72, pow((tt - 0.7) / 0.3, 2.0)) : 1.0);
			if (abs(mlx) < ship_dims[0].y * max(pl, 0.25) * 1.02 + 0.1) {
				discard;
			}
		}
	}
	float h = 0.0;
	vec2 g = vec2(0.0);
	add_wave(wave0, wave_c.x, wpos.xz, h, g);
	add_wave(wave1, wave_c.y, wpos.xz, h, g);
	add_wave(wave2, wave_c.z, wpos.xz, h, g);
	add_wave(wave3, wave_c.w, wpos.xz, h, g);
	h *= fade;
	g *= fade;

	float t = wave_time;
	vec3 to_cam = CAMERA_POSITION_WORLD - wpos;
	float dist = length(to_cam);
	// Nhìn càng xiên thì một điểm ảnh phủ càng dài trên mặt nước: tắt gợn nhỏ sớm hơn.
	float graze = clamp(abs(to_cam.y) / max(dist, 0.001) * 2.5, 0.25, 1.0);
	float hs = 0.0;
	vec2 gc = chop_grad(wpos.xz, t, dist, graze, hs) * fade * (1.0 + storm_amt * 0.6);
	vec3 n1 = texture(detail_normal, wpos.xz * 0.021 + vec2(t * 0.012, t * 0.007)).rgb * 2.0 - 1.0;
	vec3 n2 = texture(detail_normal, wpos.xz * 0.067 + vec2(-t * 0.019, t * 0.014)).rgb * 2.0 - 1.0;
	float detail = 0.16 * (1.0 - smoothstep(80.0, 700.0, dist)) + 0.025;
	// Gợn lăn tăn sát camera cho mặt nước có hạt.
	vec3 n0 = texture(detail_normal, wpos.xz * 0.27 + vec2(t * 0.050, -t * 0.036)).rgb * 2.0 - 1.0;
	vec2 dn = (n1.xy + n2.xy) * detail * (1.0 + storm_amt * 1.5) + n0.xy * 0.10 * (1.0 - smoothstep(10.0, 60.0, dist));
	// Mưa: gợn lấm tấm dày đặc trên mặt nước gần camera.
	if (rain_amt > 0.01) {
		vec3 r1 = texture(detail_normal, wpos.xz * 0.9 + vec2(t * 0.7, -t * 0.55)).rgb * 2.0 - 1.0;
		vec3 r2 = texture(detail_normal, wpos.xz * 1.7 + vec2(-t * 0.9, t * 0.8)).rgb * 2.0 - 1.0;
		dn += (r1.xy + r2.xy) * 0.35 * rain_amt * (1.0 - smoothstep(20.0, 140.0, dist));
	}
	vec3 nw = normalize(vec3(-g.x - gc.x + dn.x, 1.0, -g.y - gc.y + dn.y));
	if (!FRONT_FACING) {
		nw = -nw;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	if (!FRONT_FACING) {
		// Nhìn từ dưới nước lên: mặt nước sáng, hơi trong, không vẽ bọt theo độ sâu.
		float glint = pow(clamp(nw.y * -1.0, 0.0, 1.0), 2.0);
		ALBEDO = mix(vec3(0.10, 0.45, 0.55), vec3(0.65, 0.90, 0.95), glint * 0.6 + 0.15);
		EMISSION = ALBEDO * 0.35;
		ROUGHNESS = 0.2;
		SPECULAR = 0.3;
		ALPHA = 0.82;
	} else {

	// Độ sâu nước tính từ depth buffer.
	float depth_raw = texture(depth_tex, SCREEN_UV).x;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth_raw, 1.0);
	view.xyz /= view.w;
	// Vật nằm TRƯỚC mặt nước (dây, cột buồm) không phải là "nước nông": coi như nước sâu để khỏi vẽ bọt.
	float depth_diff = -view.z + VERTEX.z;
	float water_depth = depth_diff < -0.05 ? 100.0 : max(0.0, depth_diff);
	// Thân tàu dưới mặt nước không phải đáy nông: quanh tàu vẫn là nước sâu, chỉ có viền bọt vỡ sát mạn.
	float hull_foam = 0.0;
	float hull_near = 0.0;
	// Bề rộng dải bọt đổi dần dọc thân tàu (trước là dải đều tăm tắp, đốm to như da báo).
	float hw_n = texture(foam_noise, wpos.xz * 0.06 + vec2(TIME * 0.02, -TIME * 0.013)).r;
	for (int i = 0; i < 8; i++) {
		if (i >= ship_count) {
			break;
		}
		vec2 rel0 = wpos.xz - ship_data[i].xy;
		float reach = ship_dims[i].x + 12.0;
		if (dot(rel0, rel0) > reach * reach) {
			continue;
		}
		float d0 = hull_dist(i, wpos.xz);
		hull_near = max(hull_near, 1.0 - smoothstep(4.0, 9.0, d0));
		float sp0 = clamp(ship_data[i].w / 12.0, 0.0, 1.0);
		float hw = (0.5 + sp0 * 1.5) * mix(0.45, 1.4, hw_n);
		hull_foam = max(hull_foam, (1.0 - smoothstep(0.0, hw, d0)) * (0.55 + 0.45 * sp0));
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

	// Khúc xạ: lệch ảnh đáy theo gợn sóng, mạnh hơn khi nước sâu hơn; nếu chỗ lệch tới là vật nổi
	// TRƯỚC mặt nước (chân người, mạn tàu) thì thôi không lệch, kẻo vật đó lem xuống nước.
	// Gần mép khung thì lệch ít dần: lệch ra ngoài ảnh là lặp pixel mép thành sọc.
	vec2 edge = min(SCREEN_UV, 1.0 - SCREEN_UV);
	float rfade = smoothstep(0.0, 0.08, min(edge.x, edge.y));
	vec2 ruv = SCREEN_UV + (NORMAL.xy) * 0.035 * rfade * clamp(water_depth / 3.0, 0.0, 1.0) / (1.0 + dist * 0.03);
	float rd = texture(depth_tex, ruv).x;
	vec4 rview = INV_PROJECTION_MATRIX * vec4(ruv * 2.0 - 1.0, rd, 1.0);
	rview.xyz /= rview.w;
	float rdiff = -rview.z + VERTEX.z;
	if (rdiff < 0.05) {
		ruv = SCREEN_UV;
		rdiff = water_depth;
	}
	float path = mix(max(rdiff, 0.0), 100.0, hull_near);
	path = path * (1.0 + 1.2 * beast_near) + 0.35 * beast_near;
	vec3 trans = exp(-absorb * path);
	trans *= 1.0 - 0.3 * beast_near;
	// Đáy sâu quá vài mét thì coi như không thấy (đáy đảo có mép lưới bậc thang ở ~10 m sâu).
	float vd_bottom = path * clamp(abs(to_cam.y) / max(dist, 0.001) + 0.08, 0.0, 1.0);
	trans *= 1.0 - smoothstep(3.5, 8.0, vd_bottom);
	vec3 bottom = texture(screen_tex, ruv).rgb;

	// Màu thân nước (ánh sáng tán xạ ngược từ trong lòng nước): sâu lam đậm, đỉnh sóng sáng hơn.
	float hh = h + hs;
	vec3 body = mix(deep_color, mid_color, smoothstep(-0.7, 0.9, hh));
	// Nước nông trên cát: tán xạ ngả xanh ngọc (ánh sáng dội lên từ đáy sáng). Tính theo độ sâu thẳng
	// đứng (ước từ quãng tia nhìn xuyên nước) để đứng trên bãi nhìn xiên vẫn thấy dải nước ngọc ven bờ.
	float vdepth = water_depth * clamp(abs(to_cam.y) / max(dist, 0.001) + 0.08, 0.0, 1.0);
	body = mix(shallow_color, body, smoothstep(0.0, 4.0, vdepth));
	// Nắng xuyên qua đỉnh sóng: nhìn ngược nắng thì ngọn sóng ửng xanh ngọc.
	vec3 view_dir = -to_cam / max(dist, 0.001);
	vec2 sun_flat = normalize(sun_dir.xz + vec2(0.0001));
	float through = pow(max(dot(normalize(view_dir.xz + vec2(0.0001)), sun_flat), 0.0), 3.0);
	body += vec3(0.010, 0.120, 0.100) * smoothstep(0.0, 0.9, hh) * (0.25 + through) * sun_power * (1.0 - storm_amt);
	// Bão: nước xám xanh tối.
	body = mix(body, vec3(0.05, 0.10, 0.13), storm_amt * 0.55);

	// --- Bọt ---
	float fn = texture(foam_noise, wpos.xz * 0.05 + vec2(t * 0.012, -t * 0.008)).r;
	float fn2 = texture(foam_noise, wpos.xz * 0.13 + vec2(-t * 0.02, t * 0.015)).r;
	float shore = 1.0 - smoothstep(0.0, 1.8, water_depth);
	float foam = shore * smoothstep(0.25, 0.55, fn * 0.6 + fn2 * 0.4 + shore * 0.35);
	// Sóng bạc đầu: ngọn sóng cao + dốc vỡ thành mảng bọt, càng gió càng nhiều; vệt bọt cũ loang mỏng
	// kéo dài theo hướng gió ở chân sóng.
	float amp = 1.03 * amp_scale;
	float crest = smoothstep(0.35, 0.9, h / amp);
	float cover = clamp(wind_amt * 0.6 + storm_amt * 0.1, 0.0, 0.7);
	vec2 wuv = vec2(dot(wpos.xz, vec2(0.96, 0.28)), dot(wpos.xz, vec2(-0.28, 0.96)));
	// Mảng bọt rời rạc (nhiễu to) có mép vụn (nhiễu nhỏ), trôi chậm theo sóng.
	float brk = texture(foam_noise, wuv * vec2(0.022, 0.05) + vec2(-t * 0.018, t * 0.006)).r;
	float brk2 = texture(foam_noise, wpos.xz * 0.19 + vec2(t * 0.04, t * 0.02)).r;
	float cap = crest * smoothstep(0.80 - cover * 0.36, 0.93 - cover * 0.30, brk * 0.85 + brk2 * 0.22)
		* mix(1.0, smoothstep(0.25, 0.6, brk2), cover);
	foam += cap * (0.6 + 0.4 * cover) * (1.0 - smoothstep(400.0, 1500.0, dist) * 0.6);
	// Bão: bọt trắng xoá trên đỉnh sóng và vệt bọt kéo dài theo gió.
	foam += storm_amt * smoothstep(0.3 * amp_scale, 0.9 * amp_scale, h) * smoothstep(0.5, 0.8, fn * 0.7 + fn2 * 0.5) * 0.55;

	// Vệt nước sau tàu: lằn nước xáo trộn sau đuôi (bọt + nước bọt khí màu ngọc nhạt) và hai cánh sóng
	// Kelvin xoè ~19° hai bên, có vạch sóng chéo như vảy cá.
	float wake = 0.0;
	float churn_col = 0.0;
	for (int i = 0; i < 8; i++) {
		if (i >= ship_count) {
			break;
		}
		vec2 rel = wpos.xz - ship_data[i].xy;
		if (dot(rel, rel) > 250000.0) {
			continue;
		}
		float hd = ship_data[i].z;
		vec2 f = vec2(-sin(hd), -cos(hd));
		vec2 r = vec2(cos(hd), -sin(hd));
		float lz = -dot(rel, f);
		float lx = dot(rel, r);
		float sp = clamp(ship_data[i].w / 14.0, 0.0, 1.0);
		if (sp < 0.01) {
			continue;
		}
		float hl = ship_dims[i].x;
		float hb = ship_dims[i].y;
		float behind = lz - hl * 0.7;
		float bh = max(behind, 0.0);
		// Lằn nước hẹp sát đuôi rồi loe dần, mép lượn theo nhiễu chứ không thẳng như thước kẻ.
		float wob = (texture(foam_noise, vec2(lz * 0.012, 0.3) + ship_data[i].xy * 0.001).r - 0.5) * (2.0 + bh * 0.08);
		float width = hb * (0.45 + 0.2 * sp) + bh * 0.075;
		float core = step(0.0, behind + 2.0) * (1.0 - smoothstep(width * 0.25, width, abs(lx + wob)));
		// Bọt vụn trong lằn nước: dày ở sát đuôi, rã thành mảng rồi tan nhanh; nước xáo trộn còn lâu hơn.
		float bub = texture(foam_noise, vec2(lx * 0.20, lz * 0.06) + vec2(0.0, t * 0.02) + ship_data[i].xy * 0.001).r;
		float fresh = exp(-bh / (16.0 + 18.0 * sp));
		float trail = core * exp(-bh / (45.0 * sp + 4.0)) * smoothstep(0.78 - 0.5 * fresh, 0.95 - 0.25 * fresh, bub * 0.75 + fn2 * 0.4);
		churn_col = max(churn_col, core * sp * exp(-bh / (90.0 * sp + 4.0)));
		float along = lz + hl * 0.9;
		float arm_x = hb * 0.3 + along * 0.354;
		float vdist = abs(abs(lx) - arm_x);
		float arm = step(0.0, along) * (1.0 - smoothstep(0.0, 0.6 + along * 0.05, vdist))
			* exp(-along / (55.0 * sp + 2.0));
		// Vạch sóng chéo dọc cánh (sóng ngang của Kelvin), lặp theo quãng đường đi.
		float cusp = 0.55 + 0.45 * sin(along * 1.6 - abs(lx) * 0.9 + t * 3.0);
		float patchy = mix(0.25, 1.0, smoothstep(0.35, 0.7, fn)) * mix(0.5, 1.0, fn2);
		wake += (trail * 0.9 * sp + arm * cusp * 0.28 * sp * patchy);
	}
	float churn = texture(foam_noise, wpos.xz * 0.34 + vec2(t * 0.05, t * 0.031)).r;
	// Bọt ren sát mạn: đứt quãng theo nhiễu nhỏ, dày dần về phía thân tàu.
	float lace = smoothstep(0.42, 0.66, churn * 0.5 + fn2 * 0.25 + brk2 * 0.25 + hull_foam * 0.22);
	foam += hull_foam * lace * 0.9;
	foam = clamp(foam + wake, 0.0, 1.0);
	// Nước bị chân vịt / mũi tàu xáo trộn chứa bọt khí li ti: sáng và ngả ngọc.
	body = mix(body, vec3(0.06, 0.26, 0.28), churn_col * 0.35);

	// Phản chiếu trời do Godot tính (bản đồ phản xạ của bầu trời, Fresnel theo góc nhìn): nhìn xiên
	// thì nước gần như gương trời, nhìn thẳng xuống thì thấy lòng nước / đáy.
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = 0.02 + 0.98 * pow(1.0 - nv, 5.0);
	// Xa thì gợn nhỏ hơn điểm ảnh: mặt nước trung bình phẳng hơn, Fresnel tiến về góc nhìn xiên của mặt phẳng.
	float fres_flat = 0.02 + 0.98 * pow(1.0 - clamp(abs(to_cam.y) / max(dist, 0.001), 0.0, 1.0), 5.0);
	fres = mix(fres, fres_flat, smoothstep(150.0, 1200.0, dist) * 0.6);
	// Mặt trời thấp: trời chân vàng / đỉnh tím chênh rất lớn, gợn nhỏ làm phản chiếu nhảy giữa hai màu -> lốm đốm.
	// Làm phẳng bớt pháp tuyến cho tia phản chiếu khi mặt trời thấp (ban ngày giữ nguyên chi tiết).
	float low_sun = (1.0 - smoothstep(0.05, 0.4, sun_dir.y)) * (1.0 - night_amt);
	vec3 rv = reflect(view_dir, normalize(mix(nw, vec3(0.0, 1.0, 0.0), 0.55 * low_sun)));
	vec3 rvc = reflect(view_dir, normalize(mix(nw, vec3(0.0, 1.0, 0.0), 0.8)));
	vec3 refl = sky_reflect(normalize(vec3(rv.x, max(rv.y, 0.0) + 0.02, rv.z)), normalize(vec3(rvc.x, max(rvc.y, 0.0) + 0.02, rvc.z)));
	float opaque = 1.0 - dot(trans, vec3(0.333));
	vec3 amb = mix(sky_hor, sky_top, 0.5) * sky_energy * amb_energy;
	vec3 base = body * opaque * (1.0 - fres);
	ALBEDO = mix(base, foam_color, foam);
	EMISSION = (bottom * trans * (1.0 - fres) + refl * fres + base * amb) * (1.0 - foam) + foam_color * amb * 0.8 * foam;
	ROUGHNESS = mix(0.04 + 0.05 * smoothstep(200.0, 1500.0, dist), 0.7, foam);
	SPECULAR = mix(0.5, 0.2, foam);
	METALLIC = 0.0;
	ALPHA = 1.0;
	}
}

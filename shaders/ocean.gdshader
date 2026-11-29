shader_type spatial;
render_mode world_vertex_coords, cull_disabled;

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

uniform vec3 center = vec3(0.0);
uniform float fade_start = 520.0;
uniform float fade_end = 790.0;
uniform float is_far = 0.0;
uniform float hole_radius = 770.0;

uniform vec3 deep_color : source_color = vec3(0.015, 0.13, 0.27);
uniform vec3 mid_color : source_color = vec3(0.03, 0.27, 0.40);
uniform vec3 shallow_color : source_color = vec3(0.14, 0.62, 0.60);
uniform vec3 foam_color : source_color = vec3(0.93, 0.97, 1.0);
uniform vec3 sky_tint : source_color = vec3(0.55, 0.70, 0.84);
uniform vec3 sun_dir = vec3(0.3, 0.7, 0.4);
uniform float sun_power = 1.0;

uniform sampler2D detail_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D foam_noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;

// Vệt nước sau tàu: xy = vị trí xz, z = hướng (rad), w = tốc độ.
uniform vec4 ship_data[8];
uniform vec4 ship_dims[8];
uniform int ship_count = 0;
uniform float hull_mask = 0.0;   // 1 = bỏ mặt nước nằm trong thân tàu số 0 (khi người chơi ở khoang dưới)

varying vec3 wpos;
varying float fade;

void add_wave(vec4 w, float c, vec2 p, inout float h, inout vec2 g) {
	float ph = w.z * (dot(w.xy, p) - c * wave_time);
	h += w.w * amp_scale * sin(ph);
	g += w.w * amp_scale * w.z * cos(ph) * w.xy;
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

void fragment() {
	if (is_far > 0.5 && distance(wpos.xz, center.xz) < hole_radius) {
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
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	vec3 n1 = texture(detail_normal, wpos.xz * 0.045 + vec2(t * 0.020, t * 0.012)).rgb * 2.0 - 1.0;
	vec3 n2 = texture(detail_normal, wpos.xz * 0.11 + vec2(-t * 0.028, t * 0.021)).rgb * 2.0 - 1.0;
	float detail = 0.50 * (1.0 - smoothstep(120.0, 900.0, dist)) + 0.06;
	// Gợn lăn tăn sát camera cho mặt nước có hạt.
	vec3 n0 = texture(detail_normal, wpos.xz * 0.31 + vec2(t * 0.055, -t * 0.040)).rgb * 2.0 - 1.0;
	vec2 dn = (n1.xy + n2.xy) * detail * (1.0 + storm_amt * 0.8) + n0.xy * 0.22 * (1.0 - smoothstep(14.0, 90.0, dist));
	// Mưa: gợn lấm tấm dày đặc trên mặt nước gần camera.
	if (rain_amt > 0.01) {
		vec3 r1 = texture(detail_normal, wpos.xz * 0.9 + vec2(t * 0.7, -t * 0.55)).rgb * 2.0 - 1.0;
		vec3 r2 = texture(detail_normal, wpos.xz * 1.7 + vec2(-t * 0.9, t * 0.8)).rgb * 2.0 - 1.0;
		dn += (r1.xy + r2.xy) * 0.35 * rain_amt * (1.0 - smoothstep(20.0, 140.0, dist));
	}
	vec3 nw = normalize(vec3(-g.x + dn.x, 1.0, -g.y + dn.y));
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
		hull_foam = max(hull_foam, (1.0 - smoothstep(0.0, 1.4 + sp0 * 1.8, d0)) * (0.65 + 0.35 * sp0));
	}
	water_depth = mix(water_depth, 100.0, hull_near);

	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 col = mix(deep_color, mid_color, smoothstep(-0.7, 0.9, h));
	col = mix(shallow_color, col, smoothstep(0.0, 9.0, water_depth));
	col = mix(col, sky_tint, fres * 0.55);
	// Nắng xuyên qua đỉnh sóng: nhìn ngược nắng thì ngọn sóng ửng xanh ngọc.
	vec3 view_dir = normalize(wpos - CAMERA_POSITION_WORLD);
	vec2 sun_flat = normalize(sun_dir.xz + vec2(0.0001));
	float through = pow(max(dot(normalize(view_dir.xz + vec2(0.0001)), sun_flat), 0.0), 3.0);
	col += vec3(0.010, 0.110, 0.095) * smoothstep(0.0, 0.9, h) * (0.25 + through) * sun_power * (1.0 - storm_amt);
	// Bão: nước xám xanh tối.
	col = mix(col, vec3(0.05, 0.10, 0.13), storm_amt * 0.55);

	float fn = texture(foam_noise, wpos.xz * 0.05 + vec2(t * 0.012, -t * 0.008)).r;
	float fn2 = texture(foam_noise, wpos.xz * 0.13 + vec2(-t * 0.02, t * 0.015)).r;
	float shore = 1.0 - smoothstep(0.0, 1.8, water_depth);
	float foam = shore * smoothstep(0.25, 0.55, fn * 0.6 + fn2 * 0.4 + shore * 0.35);
	foam += smoothstep(0.55 * amp_scale, 0.95 * amp_scale, h) * smoothstep(0.45, 0.7, fn) * 0.55;
	// Bão: bọt trắng xoá trên đỉnh sóng và vệt bọt kéo dài theo gió.
	foam += storm_amt * smoothstep(0.2 * amp_scale, 0.8 * amp_scale, h) * smoothstep(0.35, 0.65, fn * 0.7 + fn2 * 0.5) * 0.8;

	float wake = 0.0;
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
		float hl = ship_dims[i].x;
		float hb = ship_dims[i].y;
		float behind = lz - hl * 0.7;
		float trail = step(0.0, behind) * exp(-behind / (38.0 * sp + 1.0))
			* (1.0 - smoothstep(hb * 0.25 + behind * 0.05, hb * 0.75 + behind * 0.11, abs(lx)));
		float along = lz + hl * 0.9;
		float vdist = abs(abs(lx) - (hb * 0.3 + along * 0.30));
		float vee = step(0.0, along) * (1.0 - smoothstep(0.0, 0.5 + along * 0.035, vdist))
			* exp(-along / (26.0 * sp + 1.0));
		float patchy = mix(0.15, 1.0, smoothstep(0.35, 0.7, fn)) * mix(0.4, 1.0, fn2);
		wake += (trail * 0.75 + vee * 0.5) * sp * patchy;
	}
	float churn = texture(foam_noise, wpos.xz * 0.34 + vec2(t * 0.05, t * 0.031)).r;
	foam += hull_foam * smoothstep(0.42, 0.68, churn * 0.65 + fn2 * 0.35 + hull_foam * 0.12);
	foam = clamp(foam + wake, 0.0, 1.0);

	ALBEDO = mix(col, foam_color, foam);
	ROUGHNESS = mix(0.07, 0.6, foam);
	SPECULAR = 0.55;
	METALLIC = 0.0;
	ALPHA = max(mix(0.5, 1.0, smoothstep(0.0, 3.5, water_depth)), foam);
	}
}

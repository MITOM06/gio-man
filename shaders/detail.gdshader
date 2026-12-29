shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// Chi tiết tàu (cột, lan can, giá súng, đồ đạc). UV = (dọc thớ, ngang thớ) theo mét, UV2 = 0..1 trên mặt hộp để làm
// cạnh mòn tròn. COLOR.rgb = màu, COLOR.a = loại vật liệu (ShipBuilder.M_*); 1 = tự đoán theo màu như trước
// (sẫm trung tính là sắt, vàng là đồng, còn lại là gỗ). Mesh không có UV thì chiếu theo trục.

#include "res://shaders/ship_wood.gdshaderinc"

uniform sampler2D spar_a : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D spar_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D iron_a : repeat_enable, filter_linear_mipmap;
uniform sampler2D iron_n : repeat_enable, filter_linear_mipmap;
uniform sampler2D cloth_a : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cloth_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float age : hint_range(0.0, 1.0) = 0.35;

varying vec3 lpos;
varying vec3 lnrm;

// Xà ngang xoay quanh cột (ShipRig.mark_yard): UV2.x = 2 x (vị trí cột dọc tàu + 50 m, tính bằng cm) + UV2.x thật.
instance uniform float brace = 0.0;

void vertex() {
	lpos = VERTEX;
	lnrm = NORMAL;
	if (UV2.x > 1.5) {
		float k = floor(UV2.x * 0.5);
		UV2.x -= 2.0 * k;
		if (brace != 0.0) {
			vec2 r = vec2(cos(brace), sin(brace));
			VERTEX.z -= k * 0.01 - 50.0;
			VERTEX.xz = vec2(VERTEX.x * r.x + VERTEX.z * r.y, VERTEX.z * r.x - VERTEX.x * r.y);
			VERTEX.z += k * 0.01 - 50.0;
			NORMAL.xz = vec2(NORMAL.x * r.x + NORMAL.z * r.y, NORMAL.z * r.x - NORMAL.x * r.y);
		}
	}
}

void fragment() {
	vec3 n = two_sided(normalize(NORMAL), VERTEX);
	vec3 c = COLOR.rgb;
	int id = int(COLOR.a * 16.0 + 0.5);
	float mx = max(c.r, max(c.g, c.b));
	if (id >= 16) {
		if (mx <= 0.17 && abs(c.r - c.b) <= 0.025) {
			id = 1;
		} else if (c.r >= 0.6 && c.g >= 0.45 && c.g <= 0.72 && c.b <= 0.28) {
			id = 2;
		}
	}
	vec2 uv = UV;
	vec2 fuv = fwidth(UV);
	if (fuv.x + fuv.y < 1e-9) {
		vec3 an = abs(lnrm);
		uv = an.y > 0.7 ? lpos.zx : (an.x > an.z ? lpos.zy : lpos.xy);
		fuv = fwidth(uv);
	}
	float px = max(max(fuv.x, fuv.y), 1e-5);
	vec3 nt = vec3(0.5, 0.5, 1.0);
	float depth = 1.0;
	vec3 col;
	float rough = 0.8;
	float metal = 0.0;
	float n1 = texture(noise, uv * 0.37 + lpos.zy * 0.05).r;

	// Khoảng cách tới cạnh hộp (m): cạnh mòn sáng, góc tối.
	vec2 f2 = fwidth(UV2);
	float edge = 1.0;
	vec2 toward = vec2(0.0);
	if (f2.x > 1e-9 && f2.y > 1e-9) {
		vec2 size = fuv / f2;
		vec2 e = min(UV2, 1.0 - UV2) * size;
		edge = min(e.x, e.y);
		toward = e.x < e.y ? vec2(sign(UV2.x - 0.5), 0.0) : vec2(0.0, sign(UV2.y - 0.5));
	}
	float bev = 1.0 - smoothstep(0.0, 0.011, edge);
	float bev_k = 1.0 - smoothstep(0.006, 0.03, px);

	if (id == 1) {
		// Sắt: tôi đen, gỉ ở chỗ đọng nước.
		vec3 t = texture(iron_a, uv * 1.3).rgb * 2.0;
		float r = texture(masks, uv * 0.9 + 0.31).g;
		float rust = smoothstep(0.62 - 0.22 * age, 1.0 - 0.18 * age, r * 0.7 + n1 * 0.6);
		vec3 tg = mix(vec3(dot(t, vec3(0.33))), t, 0.45);
		col = mix(c * tg * 1.15, vec3(0.170, 0.095, 0.058) * tg, rust * 0.80);
		rough = mix(0.46 + 0.2 * n1, 0.92, rust);
		metal = mix(0.80, 0.10, rust);
		nt = texture(iron_n, uv * 1.3).rgb;
		depth = 0.6 + rust;
		col += bev * bev_k * 0.05 * (1.0 - rust);
	} else if (id == 2 || id == 3) {
		// Đồng thau / gỗ thếp vàng: xỉn trong khe, sáng ở cạnh; thếp vàng tróc lộ lớp đỏ và gỗ.
		vec3 t = texture(iron_a, uv * 0.8 + 0.4).rgb * 2.0;
		float dull = smoothstep(0.35, 0.75, n1 + 0.25 * age);
		col = c * mix(1.0, 0.52, dull) * mix(vec3(1.0), t, 0.35);
		rough = mix(0.34, 0.62, dull);
		metal = mix(0.85, 0.55, dull);
		if (id == 3) {
			float peel = smoothstep(0.92 - 0.55 * age, 1.05 - 0.45 * age, texture(masks, uv * 0.7).r * 0.8 + n1 * 0.5);
			col = mix(col, vec3(0.26, 0.13, 0.07), peel);
			metal *= 1.0 - peel;
			rough = mix(rough, 0.85, peel);
		}
		col *= 1.0 + bev * bev_k * 0.35;
	} else if (id == 4) {
		// Dây thừng: ba tao xoắn quanh trục (u dọc dây, v quanh dây, theo mét).
		float tw = fract(uv.x * 14.0 + uv.y * 20.0) * 2.0 - 1.0;
		float k = 1.0 - smoothstep(0.02, 0.05, px);
		col = c * (1.0 - 0.45 * tw * tw * k) * (0.85 + 0.3 * n1);
		rough = 0.95;
	} else if (id == 5 || id == 6) {
		// Vải bố / da.
		vec3 t = vec3(texture(cloth_a, uv * 2.4).r * 2.0);
		float dirt = smoothstep(0.45, 0.85, n1);
		col = c * mix(vec3(1.0), t, id == 5 ? 1.0 : 0.3) * (1.0 - dirt * (0.12 + 0.3 * age));
		nt = texture(cloth_n, uv * 2.4).rgb;
		depth = id == 5 ? 1.0 : 0.3;
		rough = id == 5 ? 0.95 : 0.62;
	} else if (id == 7) {
		// Gạch lò: viên 22 x 7 cm, vữa.
		vec2 q = uv / vec2(0.22, 0.075);
		float row = floor(q.y);
		q.x += 0.5 * mod(row, 2.0);
		vec2 f = fract(q);
		vec2 d = min(f, 1.0 - f) * vec2(0.22, 0.075);
		float joint = 1.0 - smoothstep(0.004, 0.009 + px, min(d.x, d.y));
		float r = hash21(vec2(floor(q.x), row));
		col = mix(c * (0.72 + 0.5 * r) * (0.8 + 0.4 * n1), vec3(0.36, 0.33, 0.29), joint);
		rough = 0.95;
	} else if (id == 8) {
		// Cột, xà, sào tiện tròn: thớ chạy dọc cây, nứt dọc.
		vec3 t = texture(spar_a, vec2(uv.x * 0.42, uv.y * 0.55 + 0.13)).rgb * 2.0;
		nt = texture(spar_n, vec2(uv.x * 0.42, uv.y * 0.55 + 0.13)).rgb;
		col = c * mix(vec3(1.0), t, 0.80) * (0.86 + 0.26 * n1);
		col = mix(col, vec3(dot(col, vec3(0.33))), 0.12 + 0.25 * age);
		rough = 0.72;
		depth = 1.1;
	} else if (id == 9) {
		// Gỗ cháy than.
		vec3 t = texture(spar_a, uv * vec2(0.8, 1.2)).rgb * 2.0;
		nt = texture(spar_n, uv * vec2(0.8, 1.2)).rgb;
		col = vec3(0.055, 0.05, 0.048) * t * (0.7 + 0.8 * n1);
		depth = 1.8;
		rough = 0.92;
	} else if (id == 11) {
		// Khoảng tối (lòng lỗ pháo, miệng hầm).
		col = c * 0.35;
		rough = 1.0;
	} else {
		// Ván xẻ (16) hoặc ván sơn (10): mỗi mặt lấy một tấm ván thật; mặt rộng hơn 0,34 m thì ghép nhiều tấm.
		vec2 size = fuv / max(f2, vec2(1e-6));
		bool wide = f2.y < 1e-9 || size.y > 0.34;
		Board b;
		if (wide) {
			b = plank(uv, 0.21, 5.0, 0.003, fuv.x, fuv.y);
		} else {
			float r = hash21(floor(vec2(uv.x - UV2.x * size.x, uv.y - UV2.y * size.y) * 37.0));
			float pick = floor(r * 8.0);
			vec2 at = vec2(uv.x * 0.27, (pick + 0.06 + clamp(UV2.y, 0.0, 1.0) * clamp(size.y / 0.27, 0.15, 0.88)) * 0.125);
			vec2 gx = vec2(dFdx(uv.x) * 0.27, dFdx(uv.y) * 0.43);
			vec2 gy = vec2(dFdy(uv.x) * 0.27, dFdy(uv.y) * 0.43);
			b.col = textureGrad(board_a, at, gx, gy).rgb * 2.0;
			b.nrm = textureGrad(board_n, at, gx, gy).rgb;
			b.rnd = r;
			b.seam = 0.0;
			b.lip = 0.0;
		}
		nt = b.nrm;
		vec3 wood = c * mix(vec3(1.0), b.col, 0.92) * (0.84 + 0.30 * b.rnd);
		wood = mix(wood, vec3(dot(wood, vec3(0.33))) * vec3(1.05, 1.0, 0.92), 0.08 + 0.22 * age);
		rough = 0.80;
		if (id == 10) {
			float peel = smoothstep(0.98 - age * 0.55, 1.12 - age * 0.48, texture(masks, uv * 0.42).r + (n1 - 0.5) * 0.8 + bev * 0.4 * age);
			vec3 coat = mix(c, vec3(dot(c, vec3(0.30, 0.59, 0.11))), 0.10 + 0.2 * age) * mix(vec3(1.0), b.col, 0.28) * (0.88 + 0.24 * n1);
			wood = mix(coat, vec3(0.34, 0.285, 0.23) * b.col, peel);
			rough = mix(0.58, 0.85, peel);
			depth = 0.55;
		}
		col = mix(wood, vec3(0.05, 0.043, 0.036), b.seam * 0.8);
		// Cạnh bị mòn: nhạt và nhẵn hơn; trong góc bám bụi.
		col = mix(col, col * 1.28 + 0.02, bev * bev_k * 0.7);
		col *= 1.0 - 0.10 * smoothstep(0.5, 0.8, n1);
	}

	ALBEDO = pow(max(col, vec3(0.0)), vec3(2.2));
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.4;
	if (id != 4 && id != 7 && id != 11) {
		n = bump(n, VERTEX, uv, nt, depth);
	}
	if (bev > 0.0 && bev_k > 0.0 && id != 11) {
		mat3 fr = uv_frame(n, VERTEX, UV);
		n = normalize(n + (fr[0] * toward.x + fr[1] * toward.y) * bev * bev_k * 0.75);
	}
	NORMAL = n;
}

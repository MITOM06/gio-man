shader_type spatial;
render_mode cull_back;
// Cá lớn (scripts/sea_beast.gd): sóng uốn chạy từ đầu về đuôi (cá: ngang; cá voi: dọc; manta: vỗ cánh),
// nhịp (phase) do script cộng dồn theo tốc độ bơi; màu ngụy trang lưng sẫm bụng trắng theo loài.

uniform int species = 0;          // 0 cá mập trắng, 1 cá voi sát thủ, 2 manta, 3 cá nhà táng, 4 cá voi lưng gù
uniform vec3 tint : source_color = vec3(0.30, 0.36, 0.42);
uniform vec3 belly_color : source_color = vec3(0.90, 0.90, 0.88);
uniform float vertical = 0.0;
uniform float phase = 0.0;
uniform float amp = 0.05;         // biên độ ở chóp đuôi (đơn vị thân); 0 = chết, nằm yên
uniform float bend = 0.0;         // thân cong theo vòng lượn
uniform float lift = 0.0;         // giơ đuôi lên trước khi đập (cá voi)
// Cá chết: thân mềm rủ theo trọng lực. droop = hướng trọng lực trong hệ thân × độ võng; phần trong khoảng droop_at.x ± droop_at.y
// (đơn vị thân, dọc trục) được đỡ, càng ra xa càng rủ. fin_limp: vây xuôi xuống. bed: mặt boong (pháp tuyến, khoảng cách), bẹp theo.
uniform vec3 droop = vec3(0.0);
uniform vec2 droop_at = vec2(0.0, 0.2);
uniform float fin_limp = 0.0;
uniform vec2 fold = vec2(0.0);     // cá voi lưng gù: vây ngực dài bên +x / -x đổ về phía bụng chừng này rad
uniform vec4 bed = vec4(0.0, 1.0, 0.0, -9.0);

varying vec4 vc;
varying vec3 lp;

// Phải khớp BigFish._limp trong scripts/big_fish.gd.
void limp_body(inout vec3 v, inout vec3 n, vec3 p, float fin, float span) {
	float turn = p.x > 0.0 ? fold.x : fold.y;
	if (species == 4 && turn > 0.0 && abs(p.x) > 0.0735 && p.y < -0.068 && p.z > -0.08) {
		float sx = sign(p.x);
		vec2 r = vec2(v.x * sx - 0.072, v.y + 0.08);
		mat2 m = mat2(vec2(cos(turn), -sin(turn)), vec2(sin(turn), cos(turn)));
		r = m * r;
		v.x = sx * (r.x + 0.072);
		v.y = r.y - 0.08;
		vec2 nn = m * vec2(n.x * sx, n.y);
		n = vec3(nn.x * sx, nn.y, n.z);
	}
	float sag = length(droop);
	if (sag > 0.0001) {
		if (species == 2) {
			float e = max(0.0, abs(p.x) - 0.10);
			v += droop * e * e * 0.9;
			v.x -= sign(p.x) * sag * sag * e * e * e * 0.5;
			n = normalize(n - vec3(sign(p.x) * 1.8 * e * dot(n, droop), 0.0, 0.0));
		}
		float q = p.z - droop_at.x;
		float e2 = max(0.0, abs(q) - droop_at.y);
		float k = (q < 0.0 ? 1.5 : 0.8) * (species == 2 ? 0.5 : 1.0);
		v += droop * k * e2 * e2;
		v.z -= sign(q) * sag * sag * k * k * e2 * e2 * e2 * 0.667;
		n = normalize(n - vec3(0.0, 0.0, sign(q) * 2.0 * k * e2 * dot(n, droop)));
	}
	if (fin > 0.5 && fin_limp > 0.0 && species != 2) {
		v += normalize(droop + vec3(0.0, -0.0001, 0.0)) * fin_limp * span * span;
	}
	float under = bed.w - dot(v, bed.xyz);
	if (under > -0.02) {
		// Dưới mặt boong: ép phẳng lên mặt boong, phần thịt dồn sang hai bên.
		float up = 0.5 * (under + sqrt(under * under + 0.00008));
		vec3 side = cross(bed.xyz, vec3(0.0, 0.0, 1.0));
		v += bed.xyz * up + side * sign(dot(v, side)) * up * 0.55 * smoothstep(0.0, 0.03, abs(dot(v, side)));
	}
}

void vertex() {
	lp = VERTEX;
	vc = COLOR;
	if (species == 2) {
		float w = clamp(abs(lp.x) / 0.62, 0.0, 1.0);
		float ph = phase - w * 2.0 + lp.z * 3.0;
		VERTEX.y += sin(ph) * amp * 2.6 * w * w;
		if (lp.z < -0.25) {
			VERTEX.x += sin(phase * 0.5 + lp.z * 6.0) * 0.05 * (-0.25 - lp.z);
		}
	} else {
		float s = clamp(0.5 - lp.z, 0.0, 1.05);
		// Biên độ: đầu hầu như đứng yên, tăng nhanh về đuôi.
		float a = amp * (0.06 - 0.35 * s + 1.29 * s * s);
		float w = sin(phase - s * 5.0) * a;
		float k = max(0.0, s - 0.45);
		if (vertical > 0.5) {
			VERTEX.y += w + lift * k * k * 1.15;
		} else {
			VERTEX.x += w;
		}
		VERTEX.x += bend * s * s;
		float slope = cos(phase - s * 5.0) * a * 5.0;
		if (vertical > 0.5) {
			NORMAL = normalize(NORMAL - vec3(0.0, 0.0, slope * NORMAL.y));
		} else {
			NORMAL = normalize(NORMAL - vec3(0.0, 0.0, slope * NORMAL.x));
		}
	}
	limp_body(VERTEX, NORMAL, lp, COLOR.a < 0.5 ? 0.0 : COLOR.r, COLOR.b);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float blob(vec2 p, vec2 c, vec2 r) {
	return length((p - c) / r);
}

void fragment() {
	if (vc.a < 0.5) {
		ALBEDO = vc.rgb;
		ROUGHNESS = length(vc.rgb) < 0.1 ? 0.08 : 0.4;
		SPECULAR = 0.6;
	} else {
		float fin = step(0.5, vc.r);
		float k = vc.g;            // 0 bụng .. 1 sống lưng
		float span = vc.b;
		float n1 = noise(lp.zy * 38.0 + lp.x * 17.0);
		float n2 = noise(lp.zx * 120.0 + lp.y * 90.0);
		vec3 back = tint * (0.86 + 0.28 * n1);
		vec3 white = belly_color * (0.93 + 0.1 * n2);
		vec3 col = back;
		float rough = 0.34;
		if (species == 0) {
			back = mix(tint * (0.9 + 0.2 * n1), tint * 0.55, smoothstep(0.62, 0.98, k));
			// Ranh giới lưng / bụng sắc, lởm chởm.
			float line = 0.44 + (noise(vec2(lp.z * 22.0, 0.5)) - 0.5) * 0.16 + smoothstep(0.30, 0.50, lp.z) * 0.06 - smoothstep(-0.25, -0.40, lp.z) * 0.1;
			col = mix(white, back, smoothstep(line - 0.025, line + 0.025, k));
			if (fin > 0.5) {
				col = back * mix(1.0, 0.62, smoothstep(0.55, 1.0, span));
				if (lp.y < -0.02 && abs(lp.x) > 0.05 && NORMAL.y < 0.0) {
					col = white;
				}
				// Mặt dưới vây ngực trắng, chóp đen.
				vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
				if (k > 0.55 && k < 0.7 && wn.y < -0.15) {
					col = mix(white, tint * 0.25, smoothstep(0.72, 0.86, span));
				}
			} else {
				// Năm khe mang.
				float gz = (lp.z - 0.205) / 0.022;
				float gill = step(0.0, gz) * step(gz, 5.0) * (1.0 - smoothstep(0.05, 0.16, abs(fract(gz + (lp.y) * 3.0) - 0.5)));
				gill *= smoothstep(0.30, 0.42, k) * (1.0 - smoothstep(0.70, 0.78, k)) * step(0.05, abs(lp.x));
				col *= 1.0 - gill * 0.62;
				// Sẹo mờ.
				col *= 1.0 - 0.18 * step(0.82, noise(vec2(lp.z * 60.0 + lp.y * 40.0, lp.y * 260.0)));
			}
			rough = 0.42 + 0.15 * n2;
		} else if (species == 1) {
			col = tint * (0.9 + 0.15 * n1);
			if (fin < 0.5) {
				// Cằm, họng, bụng trắng; thuỳ trắng chéo lên hông sau.
				float line = mix(0.22, 0.40, smoothstep(0.24, 0.40, lp.z));
				line += (1.0 - smoothstep(-0.08, 0.04, lp.z)) * smoothstep(-0.27, -0.15, lp.z) * 0.34;
				line *= smoothstep(-0.34, -0.24, lp.z);
				float w = 1.0 - smoothstep(line - 0.015, line + 0.015, k);
				col = mix(col, white, w);
				// Mảng trắng sau mắt.
				float eye = blob(vec2(lp.z, k), vec2(0.318, 0.665), vec2(0.052, 0.095));
				col = mix(col, white, 1.0 - smoothstep(0.9, 1.1, eye));
				// Yên xám sau vây lưng.
				float saddle = blob(vec2(lp.z, k), vec2(-0.085, 0.95), vec2(0.055, 0.13));
				col = mix(col, vec3(0.085, 0.095, 0.11), (1.0 - smoothstep(0.6, 1.35, saddle + (n1 - 0.5) * 0.6)));
			} else if (lp.z < -0.36 && (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y < -0.3) {
				col = white;
			}
			rough = 0.2;
		} else if (species == 2) {
			col = tint * (0.8 + 0.35 * n1);
			vec2 q = vec2(abs(lp.x), lp.z);
			if (k < 0.5) {
				col = white;
				col = mix(col, tint * 1.6, step(0.80, noise(lp.xz * 34.0)) * (1.0 - smoothstep(0.16, 0.24, abs(lp.x))));
				col = mix(col, tint, smoothstep(0.40, 0.56, abs(lp.x)));
				// Năm cặp khe mang dưới bụng.
				float gz = (lp.z - 0.03) / 0.030;
				float gill = step(0.0, gz) * step(gz, 5.0) * (1.0 - smoothstep(0.06, 0.16, abs(fract(gz) - 0.5))) * step(0.05, q.x) * step(q.x, 0.12);
				col *= 1.0 - gill * 0.6;
			} else {
				// Hai mảng trắng trên vai.
				float sh = blob(q, vec2(0.15, 0.12), vec2(0.13, 0.045)) + (n1 - 0.5) * 0.9 + (n2 - 0.5) * 0.3;
				col = mix(col, vec3(0.05, 0.058, 0.066), 1.0 - smoothstep(0.55, 1.25, sh));
				col = mix(col, vec3(0.45, 0.47, 0.48), (1.0 - smoothstep(0.0, 0.05, abs(q.x - 0.50 + q.y * 0.6))) * 0.25);
			}
			rough = 0.6;
		} else if (species == 3) {
			col = tint * (0.82 + 0.3 * n1);
			col *= 0.9 + 0.2 * noise(vec2(lp.z * 9.0, lp.y * 14.0 + lp.x * 9.0));
			// Da nhăn dọc thân phía sau đầu.
			float wr = noise(vec2(lp.z * 16.0, atan(lp.y, lp.x) * 30.0));
			col *= 1.0 - 0.28 * smoothstep(0.52, 0.75, wr) * (1.0 - smoothstep(0.12, 0.28, lp.z));
			// Sẹo trắng trên đầu (vết mực ống, vết răng).
			float sc = noise(vec2(lp.z * 70.0 - lp.y * 110.0, lp.y * 420.0 + lp.x * 90.0));
			col = mix(col, vec3(0.14, 0.13, 0.125), smoothstep(0.80, 0.92, sc) * smoothstep(0.15, 0.35, lp.z) * 0.55);
			col = mix(col, white * 0.55, (1.0 - smoothstep(0.02, 0.16, k)) * step(0.1, lp.z) * (1.0 - fin));
			rough = 0.4;
		} else {
			col = tint * (0.85 + 0.25 * n1);
			if (fin < 0.5) {
				float w = (1.0 - smoothstep(0.24, 0.34, k + (n1 - 0.5) * 0.12)) * smoothstep(-0.10, 0.05, lp.z);
				col = mix(col, white, w);
				// Rãnh họng.
				float a = atan(lp.y + 0.02, abs(lp.x));
				float pleat = (1.0 - smoothstep(0.08, 0.2, abs(fract(a * 7.5) - 0.5))) * (1.0 - smoothstep(0.34, 0.42, k)) * step(-0.02, lp.z);
				col *= 1.0 - pleat * 0.55;
			} else if (lp.z > -0.2 && abs(lp.x) > 0.06) {
				col = mix(white * 0.8, tint, smoothstep(0.55, 0.9, noise(lp.xz * 22.0) * 0.7 + noise(lp.xz * 70.0) * 0.4));
			} else if (lp.z < -0.36 && (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y < -0.3) {
				col = mix(white * 0.55, tint, smoothstep(0.35, 0.7, noise(lp.xz * 20.0) * 0.7 + noise(lp.xz * 66.0) * 0.4));
			}
			// Hà bám lốm đốm ở đầu và vây.
			col = mix(col, vec3(0.62, 0.60, 0.54), step(0.86, noise(lp.xz * 190.0 + lp.y * 150.0)) * max(smoothstep(0.34, 0.45, lp.z), fin));
			rough = 0.36;
		}
		ALBEDO = col;
		ROUGHNESS = rough;
		SPECULAR = 0.5;
	}
}

// Da cá dùng chung cho đàn cá (sea_school) và cá lẻ (sea_creature). Mesh: scripts/sea_creatures.gd fish().
// UV = (dọc thân 0 mõm .. 1 đuôi, 0 bụng .. 1 sống lưng); UV2 = (1 nếu là vây, mắt: 0,5 tròng / 1 con ngươi).
uniform int pattern = 0;            // 0 trơn, 1 sọc đứng, 2 sọc dọc thân, 3 đốm, 4 đuôi khác màu, 5 mặt nạ, 6 chấm phát sáng
uniform vec3 col_b : source_color = vec3(0.1, 0.1, 0.12);
uniform vec3 fin_col : source_color = vec3(0.6, 0.6, 0.6);
uniform float fin_mix = 0.35;
uniform float counter = 0.6;        // bụng sáng, lưng sẫm
uniform float shine = 0.2;
uniform float bars = 3.0;
uniform float glow = 0.0;

float fs_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec3 fish_skin(vec3 body, vec2 uv, vec2 uv2, out float emit) {
	emit = 0.0;
	if (uv2.y > 0.8) {
		return vec3(0.008);
	}
	if (uv2.y > 0.3) {
		return vec3(0.62, 0.55, 0.32);
	}
	vec3 c = body;
	if (pattern == 1) {
		float b = abs(fract(uv.x * bars + 0.12 * sin(uv.y * 3.0)) - 0.5);
		c = mix(c, col_b, smoothstep(0.24, 0.19, b));
	} else if (pattern == 2) {
		c = mix(c, col_b, smoothstep(0.11, 0.07, abs(uv.y - 0.56)));
	} else if (pattern == 3) {
		vec2 g = vec2(uv.x * 16.0, uv.y * 7.0);
		vec2 id = floor(g);
		float d = length(fract(g) - 0.5 - (vec2(fs_hash(id), fs_hash(id + 7.0)) - 0.5) * 0.4);
		c = mix(c, col_b, smoothstep(0.34, 0.24, d) * step(0.25, fs_hash(id + 3.0)));
	} else if (pattern == 4) {
		c = mix(c, col_b, smoothstep(0.66, 0.74, uv.x + (uv.y - 0.5) * 0.12));
	} else if (pattern == 5) {
		c = mix(c, col_b, smoothstep(0.17, 0.13, abs(uv.x - 0.13)));
		c = mix(c, col_b, smoothstep(0.78, 0.84, uv.x));
	}
	c = mix(c, c * 0.42, counter * smoothstep(0.62, 1.0, uv.y));
	c = mix(c, mix(c, vec3(0.80, 0.82, 0.80), 0.75), counter * smoothstep(0.36, 0.12, uv.y));
	if (uv2.x > 0.5) {
		c = mix(c, fin_col, fin_mix);
	} else {
		// Nắp mang, vảy lăn tăn.
		c *= 1.0 - 0.35 * smoothstep(0.016, 0.0, abs(uv.x - 0.235 - 0.05 * sin(uv.y * PI))) * step(0.2, uv.y) * step(uv.y, 0.8);
		c *= 0.93 + 0.14 * step(0.5, fract(uv.x * 34.0 + step(0.5, fract(uv.y * 9.0)) * 0.5)) * step(0.25, uv.x);
	}
	if (pattern == 6) {
		float dx = abs(fract(uv.x * 11.0) - 0.5);
		float dy = min(abs(uv.y - 0.30), abs(uv.y - 0.12)) * 5.0;
		emit = smoothstep(0.28, 0.08, length(vec2(dx, dy))) * step(uv2.x, 0.5) * step(0.12, uv.x) * step(uv.x, 0.9);
	}
	return c;
}

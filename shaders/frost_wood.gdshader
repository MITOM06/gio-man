shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// Gỗ tàu kẹt băng: cùng ván thật với thân tàu đang chạy (ship_wood), bạc màu, sương giá bám từ mặt băng lên và
// tuyết đọng ở chỗ nằm ngửa. UV = mét, UV2.x = 2 nếu thớ chạy dọc V (cờ của GeoKit.Batch).

#include "res://shaders/ship_wood.gdshaderinc"

uniform vec3 tint = vec3(0.40, 0.31, 0.23);
uniform float plank_w = 0.27;
uniform float age = 0.8;
uniform float snow = 0.35;       // 0 = không đọng, 1 = phủ gần kín mặt nằm ngửa
uniform float rime = 1.0;        // sương giá sát mặt băng

varying vec3 lpos;
varying vec3 ln;
varying float along;

void vertex() {
	lpos = VERTEX;
	ln = NORMAL;
	along = UV2.x;
}

void fragment() {
	vec3 n = two_sided(normalize(NORMAL), VERTEX);
	vec2 q = along > 1.5 ? UV.yx : UV;
	float px = max(length(fwidth(q)), 1e-5);
	Board b = plank(q, plank_w, 5.4, 0.006, fwidth(q.x), fwidth(q.y));
	float n1 = texture(noise, vec2(lpos.z * 0.04 + lpos.x * 0.03, lpos.y * 0.10)).r;
	float n2 = texture(noise, lpos.zy * vec2(0.27, 0.33) + lpos.x * 0.21).r;
	float n3 = texture(noise, vec2(lpos.z + lpos.x * 0.8, lpos.y + lpos.x * 0.3) * 2.7).r;
	float drip = texture(noise, vec2((lpos.z + lpos.x) * 0.62, lpos.y * 0.03 + 0.3)).r;
	vec3 c = tint * mix(vec3(1.0), b.col, 0.95) * (0.74 + 0.44 * b.rnd);
	// Bạc nắng gió từng mảng, vệt nước cũ, gỉ đinh.
	float bleach = smoothstep(0.42, 0.72, n1 + (b.rnd - 0.5) * 0.4) * age;
	c = mix(c, vec3(0.45, 0.43, 0.40) * b.col, bleach * 0.42);
	c *= 1.0 - smoothstep(0.52, 0.80, drip) * 0.35;
	c *= 1.0 + b.lip * 0.13;
	c = mix(c, vec3(0.045, 0.038, 0.032), b.seam * 0.85);
	float rib = abs(fract(q.x / 1.55) - 0.5) * 1.55;
	float nd = 0.775 - rib;
	float run = (1.0 - smoothstep(0.004, 0.03, abs(nd))) * smoothstep(0.45, 0.72, texture(noise, vec2(q.x * 2.3, q.y * 0.07)).r);
	c = mix(c, vec3(0.17, 0.075, 0.035), run * 0.35 * (1.0 - smoothstep(0.03, 0.09, px)));

	vec3 lin = pow(max(c, vec3(0.0)), vec3(2.2));
	// Sương giá: dày sát mặt băng, mỏng dần lên trên, bám khe ván trước.
	float low = 1.0 - smoothstep(0.1, 1.9, lpos.y + (n2 - 0.5) * 1.1);
	float fr = clamp(low * 1.05 + smoothstep(0.60, 0.85, n2 * 0.6 + n1 * 0.5) * 0.35, 0.0, 1.0) * rime;
	fr *= 0.62 + 0.38 * smoothstep(0.30, 0.66, n3 + b.seam * 0.35);
	lin = mix(lin, vec3(0.60, 0.67, 0.75), fr * 0.78);
	// Tuyết trên mặt nằm ngửa, mép lem nhem theo hạt.
	float up = smoothstep(0.35, 0.85, ln.y);
	float lie = 0.0;
	if (up > 0.0) {      // mặt nằm: đám tuyết loang theo mặt sàn
		float s1 = texture(noise, lpos.xz * 0.09).r;
		float s2 = texture(noise, lpos.zx * 0.37 + 0.3).r;
		float s3 = texture(noise, lpos.xz * 1.9).r;
		lie = smoothstep(1.02 - snow, 1.13 - snow, s1 * 0.52 + s2 * 0.36 + s3 * 0.24) * up;
	}
	lin = mix(lin, vec3(0.72, 0.77, 0.84), lie);

	ALBEDO = lin;
	ROUGHNESS = mix(mix(0.82, 0.95, b.seam), 0.62, max(fr * 0.6, lie));
	SPECULAR = 0.4;
	NORMAL = bump(n, VERTEX, q, b.nrm, 1.15 * (1.0 - 0.75 * max(lie, fr * 0.6)));
	AO = 1.0 - 0.5 * b.seam * (1.0 - lie);
	AO_LIGHT_AFFECT = 0.4;
}

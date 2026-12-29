shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled, diffuse_lambert_wrap;
// Dây: dải mỏng luôn quay cạnh về mắt, dày đúng bán kính thật; xa quá một điểm ảnh thì giữ 1 điểm ảnh và nhạt đi, nên
// không răng cưa, không biến mất. Vẽ ở lượt trong suốt, không ghi depth: shader biển dựa vào depth để vẽ bọt.
// NORMAL = hướng dây, UV = (bên -1 / 1, m dọc dây), UV2.x = bán kính (m).

// Dây buộc vào xà ngang xoay theo xà (ShipBuilder.Ropes.spar_seg): UV2.y = 4 x (vị trí cột dọc tàu + 50 m, tính bằng cm)
// + kiểu (1 = cả hai đầu trên xà, 2 = đầu gốc, 3 = đầu ngọn), COLOR.a = dài dây / 64 m.

instance uniform float brace = 0.0;
varying float cover;
varying vec3 side_v;
varying float px_k;

vec3 swing(vec3 p, float z0) {
	vec2 r = vec2(cos(brace), sin(brace));
	p.z -= z0;
	return vec3(p.x * r.x + p.z * r.y, p.y, p.z * r.x - p.x * r.y + z0);
}

void vertex() {
	if (brace != 0.0 && UV2.y > 0.5) {
		float k = floor(UV2.y * 0.25);
		float kind = UV2.y - 4.0 * k;
		float z0 = k * 0.01 - 50.0;
		if (kind < 1.5) {
			VERTEX = swing(VERTEX, z0);
			NORMAL = swing(NORMAL, 0.0);
		} else {
			float len = max(COLOR.a * 64.0, 0.05);
			vec3 a = VERTEX - NORMAL * UV.y;
			vec3 b = a + NORMAL * len;
			if (kind < 2.5) {
				a = swing(a, z0);
			} else {
				b = swing(b, z0);
			}
			VERTEX = mix(a, b, UV.y / len);
			NORMAL = normalize(b - a);
		}
	}
	vec3 p = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 d = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 s = cross(d, normalize(-p));
	float sl = length(s);
	s = sl > 1e-4 ? s / sl : vec3(1.0, 0.0, 0.0);
	float unit = 2.0 * max(-p.z, 0.05) / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	unit = abs(unit);
	float r = UV2.x;
	float w = max(r, unit * 0.72);
	cover = clamp(r / w, 0.0, 1.0);
	px_k = clamp(r / unit, 0.0, 8.0);
	p += s * UV.x * w;
	side_v = s;
	POSITION = PROJECTION_MATRIX * vec4(p, 1.0);
	VERTEX = (inverse(MODELVIEW_MATRIX) * vec4(p, 1.0)).xyz;
}

void fragment() {
	float x = UV.x;
	// Dây tròn: pháp tuyến cong sang hai mép; ba tao xoắn khi nhìn gần.
	vec3 vv = normalize(-VERTEX);
	NORMAL = normalize(vv * sqrt(max(1.0 - x * x, 0.02)) + side_v * x * 0.9);
	float lay = fract(UV.y / max(UV2.x * 2.6, 0.012) + x * 0.62);
	float strand = 1.0 - 0.42 * pow(abs(lay - 0.5) * 2.0, 3.0) * smoothstep(2.0, 5.0, px_k);
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * strand;
	ROUGHNESS = 1.0;
	ALPHA = cover * mix(1.0, 1.0 - smoothstep(0.75, 1.0, abs(x)), smoothstep(0.5, 1.5, px_k));
}

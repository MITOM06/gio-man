shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// Mặt boong: ván dài chạy dọc tàu, khe trám hắc ín, nút gỗ che đinh ở mỗi xà, mòn nhẵn lối đi giữa, bẩn ở mép.
// UV = (x, z) cục bộ tàu theo mét.

#include "res://shaders/ship_wood.gdshaderinc"

uniform float plank_w = 0.20;
uniform float age : hint_range(0.0, 1.0) = 0.35;

void fragment() {
	vec3 n = two_sided(normalize(NORMAL), VERTEX);
	vec2 q = vec2(UV.y, UV.x);
	float px = max(length(fwidth(UV)), 1e-5);
	Board b = plank(q, plank_w, 7.0, 0.0055, fwidth(q.x), fwidth(q.y));
	float near = 1.0 - smoothstep(0.012, 0.045, px);
	float n1 = texture(noise, UV * 0.09).r;
	float n2 = texture(noise, UV * vec2(0.55, 0.21) + 0.37).r;

	vec3 c = COLOR.rgb * mix(vec3(1.0), b.col, 0.92) * (0.86 + 0.24 * b.rnd);
	// Hải quân cọ boong mỗi sáng: ván nhạt đều. Tàu lâu ngày không cọ: xám, dầu mỡ, vết đổ loang.
	float grime = smoothstep(0.72 - age * 0.50, 0.98 - age * 0.38, n1 * 0.75 + n2 * 0.45);
	c = mix(c, c * vec3(0.50, 0.46, 0.42), grime * (0.35 + 0.5 * age));
	c = mix(c, vec3(dot(c, vec3(0.33))) * vec3(1.03, 1.0, 0.94), 0.36 + 0.20 * age);
	float spill = smoothstep(0.77 - age * 0.12, 0.87 - age * 0.10, texture(noise, UV * 0.23 + vec2(0.7, 0.1)).r) * step(0.45, age);
	c = mix(c, vec3(0.10, 0.075, 0.055) * (0.6 + 0.6 * b.col.r), spill * 0.62);
	c *= 1.0 + b.lip * 0.07;
	c = mix(c, vec3(0.05, 0.043, 0.037), b.seam * 0.90);
	// Nút gỗ tròn ở từng xà ngang.
	float beam = (fract(UV.y / 1.15) - 0.5) * 1.15;
	float fv = fract(q.y / plank_w);
	vec2 nd = vec2(beam, (abs(fv - 0.5) - 0.24) * plank_w);
	float plug = smoothstep(0.012, 0.010, length(nd)) * near;
	c = mix(c, c * 0.62, plug * 0.75);

	ALBEDO = pow(max(c, vec3(0.0)), vec3(2.2));
	ROUGHNESS = 0.82 - 0.06 * grime - 0.06 * spill;      // vết loang đã khô: bóng lên thì ngược nắng thành mảng trắng
	SPECULAR = 0.35 - 0.15 * spill;
	NORMAL = bump(n, VERTEX, q, b.nrm, 0.9);
	AO = 1.0 - 0.5 * b.seam;
	AO_LIGHT_AFFECT = 0.35;
}

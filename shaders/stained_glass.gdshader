shader_type spatial;
render_mode cull_disabled, shadows_disabled, depth_draw_never;

// AF3: kính màu ghép chì của nhà thờ (scripts/hall_shell.gd). Ô kính chia theo lưới thoi lệch; màu lấy theo ô.
// Nhìn từ trong nhà (mặt sau) thì sáng theo trời, nhìn từ ngoài thì tối ban ngày, ấm vì nến ban đêm.
uniform float day = 1.0;       // 0 đêm .. 1 trưa
uniform float night_glow = 0.35;

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

vec3 pick(float h) {
	if (h < 0.22) return vec3(0.55, 0.05, 0.05);
	if (h < 0.46) return vec3(0.05, 0.14, 0.52);
	if (h < 0.66) return vec3(0.75, 0.46, 0.08);
	if (h < 0.82) return vec3(0.07, 0.36, 0.16);
	return vec3(0.72, 0.68, 0.52);
}

void fragment() {
	vec2 q = UV * vec2(9.0, 7.0);
	q = vec2(q.x + q.y, q.x - q.y) * 0.7;
	vec2 id = floor(q);
	vec2 f = abs(fract(q) - 0.5);
	float edge = max(f.x, f.y);
	float w = fwidth(edge) + 0.02;
	float lead = smoothstep(0.44 - w, 0.44 + w, edge);
	vec3 c = pick(h21(id));
	c *= 0.8 + 0.4 * h21(id + 7.0);
	bool inside = !FRONT_FACING;
	float e = inside ? day * 1.5 + 0.02 : (1.0 - day) * night_glow;
	ALBEDO = mix(c * (inside ? 0.25 : 0.12), vec3(0.02), lead);
	EMISSION = c * e * (1.0 - lead);
	ROUGHNESS = 0.25;
	ALPHA = 0.97;
}

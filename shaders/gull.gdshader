shader_type spatial;
render_mode cull_back;
// Hải âu lượn vòng trên điểm lặn: vị trí, hướng, nghiêng cánh, vỗ cánh từng đợt đều tính ở đây.

varying vec3 tint;

void vertex() {
	float r = INSTANCE_CUSTOM.x * 20.0;
	float h = INSTANCE_CUSTOM.z * 20.0;
	float dir = INSTANCE_CUSTOM.w > 0.5 ? 1.0 : -1.0;
	float a = INSTANCE_CUSTOM.y * 6.2832 + TIME * dir * 6.5 / r;
	vec3 v = VERTEX;
	// Lượn là chính, thỉnh thoảng vỗ vài nhịp.
	float burst = smoothstep(0.35, 0.8, sin(TIME * 0.55 + INSTANCE_CUSTOM.y * 40.0));
	float flap = sin(TIME * 11.0 + INSTANCE_CUSTOM.w * 9.0) * burst * 0.75 + 0.16;
	float w = UV.x;
	v.y += w * 0.62 * sin(flap) * (0.7 + 0.3 * w);
	v.x *= mix(1.0, cos(flap * 0.8), w);
	// Nghiêng vào tâm vòng.
	float bank = -dir * 0.42;
	v.xy = mat2(vec2(cos(bank), sin(bank)), vec2(-sin(bank), cos(bank))) * v.xy;
	vec3 n = NORMAL;
	n.xy = mat2(vec2(cos(bank), sin(bank)), vec2(-sin(bank), cos(bank))) * n.xy;
	// Mũi (-Z) theo tiếp tuyến của vòng.
	vec3 fwd = vec3(-sin(a), 0.0, cos(a)) * dir;
	vec3 right = cross(fwd, vec3(0.0, 1.0, 0.0));
	mat3 m = mat3(right, vec3(0.0, 1.0, 0.0), -fwd);
	float size = length(MODEL_MATRIX[0].xyz);      // cỡ con chim nằm trong ma trận; vòng lượn giữ đúng mét
	VERTEX = m * v + vec3(cos(a) * r, h + sin(TIME * 0.4 + INSTANCE_CUSTOM.y * 20.0) * 1.6, sin(a) * r) / size;
	NORMAL = m * n;
	// Nhìn từ dưới lên, bụng và cánh ngược sáng: sẫm lại cho nổi trên nền trời.
	tint = COLOR.rgb * mix(0.42, 1.0, smoothstep(-0.5, 0.3, n.y));
}

void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 0.9;
}

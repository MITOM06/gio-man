shader_type spatial;
render_mode cull_disabled;

// Cả đàn cá bơi bằng GPU: mỗi cá là một instance của MultiMesh đặt tại tâm đàn,
// quỹ đạo tính từ INSTANCE_CUSTOM = (pha, bán kính 0..1, tốc độ 0..1, độ cao 0..1). COLOR.a = cỡ cá 0..1.
uniform float radius = 6.0;
uniform float height = 2.0;
uniform float swim_speed = 1.6;
uniform float fish_size = 0.35;

varying vec3 tint;

void vertex() {
	float ph = INSTANCE_CUSTOM.x * 6.2832;
	float r = radius * mix(0.35, 1.0, INSTANCE_CUSTOM.y);
	float sp = mix(0.7, 1.3, INSTANCE_CUSTOM.z);
	float a = ph + TIME * swim_speed * sp / r;
	float rr = r * (1.0 + 0.16 * sin(a * 3.0 + ph * 5.0));
	vec3 c = vec3(cos(a) * rr, (INSTANCE_CUSTOM.w - 0.5) * height + sin(a * 2.0 + ph * 7.0) * 0.35, sin(a) * rr);
	vec3 fwd = normalize(vec3(-sin(a), 0.12 * cos(a * 2.0 + ph * 7.0), cos(a)));
	vec3 right = normalize(vec3(fwd.z, 0.0, -fwd.x));
	vec3 up = cross(fwd, right);
	vec3 v = VERTEX * fish_size * mix(0.75, 1.3, COLOR.a);
	float tw = clamp(0.45 - VERTEX.z, 0.0, 1.2);
	v.x += sin(TIME * 9.0 * sp + VERTEX.z * 5.0 + ph) * 0.11 * tw * tw * fish_size;
	VERTEX = c + right * v.x + up * v.y + fwd * v.z;
	NORMAL = normalize(right * NORMAL.x + up * NORMAL.y + fwd * NORMAL.z);
	tint = COLOR.rgb;
}

void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 0.45;
	METALLIC = 0.15;
}

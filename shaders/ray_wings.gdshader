shader_type spatial;
render_mode cull_disabled;
// Cá đuối: vỗ cánh theo sóng chạy từ thân ra mép cánh. COLOR.r = 1 mặt lưng / 0 mặt bụng, COLOR.g = độ xa thân (0..1).

uniform vec3 tint : source_color = vec3(0.16, 0.18, 0.22);
uniform vec3 belly_color : source_color = vec3(0.90, 0.90, 0.88);
uniform float flap_speed = 2.0;
uniform float flap = 0.16;

void vertex() {
	float w = COLOR.g;
	VERTEX.y += sin(TIME * flap_speed - w * 2.2 + VERTEX.z * 3.0) * flap * w * w;
}

void fragment() {
	vec3 back = tint * (0.85 + 0.15 * sin(UV.x * 40.0));
	ALBEDO = mix(belly_color, back, COLOR.r);
	ROUGHNESS = 0.55;
	SPECULAR = 0.35;
}

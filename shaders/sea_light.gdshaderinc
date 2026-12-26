// Ánh sáng dưới nước dùng chung cho san hô, cá, sinh vật đáy, đồ chìm: vệt nắng trên mặt ngửa, càng sâu càng tối và ngả xanh.
uniform sampler2D caustic : hint_default_black, filter_linear_mipmap, repeat_enable;

vec3 sea_light(vec3 lin, vec3 wp, float up, float dist) {
	float dep = -wp.y;
	if (dist < 60.0) {
		float ck = smoothstep(0.6, 2.0, dep) * exp(-dep * 0.075) * clamp(up, 0.0, 1.0) * (1.0 - smoothstep(35.0, 60.0, dist));
		float c1 = texture(caustic, wp.xz * 0.050 + vec2(TIME * 0.011, TIME * 0.007)).r;
		float c2 = texture(caustic, wp.xz * 0.063 + vec2(-TIME * 0.009, TIME * 0.012)).r;
		lin *= 1.0 + (min(c1, c2) * 5.5 + c1 * c2 * 2.0) * ck;
	}
	return lin * mix(vec3(1.0), vec3(0.34, 0.50, 0.56), smoothstep(12.0, 48.0, dep));
}

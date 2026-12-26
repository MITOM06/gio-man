shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never;
// Mặt nước trong túi khí dưới xác tàu úp, nhìn từ dưới lên: bạc lăn tăn.

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += (sin(w.x * 2.3 + TIME * 1.1) + sin(w.z * 3.1 - TIME * 0.9)) * 0.012;
	NORMAL = normalize(vec3(-cos(w.x * 2.3 + TIME * 1.1) * 0.10 - 0.06 * cos(w.x * 9.0 + w.z * 5.0 + TIME * 2.0), 1.0, -cos(w.z * 3.1 - TIME * 0.9) * 0.10 - 0.06 * cos(w.z * 8.0 - TIME * 1.7)));
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float fr = pow(1.0 - abs(dot(n, normalize(VIEW))), 2.0);
	ALBEDO = mix(vec3(0.32, 0.52, 0.56), vec3(0.70, 0.86, 0.88), fr);
	METALLIC = 0.75;
	ROUGHNESS = 0.10;
	EMISSION = vec3(0.10, 0.17, 0.18) * (0.5 + fr);
	ALPHA = 0.86;
}
